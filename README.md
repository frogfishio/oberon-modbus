# @oberon/modbus

Read and set values in controllers, energy meters, inverters and other devices that speak Modbus over a network, for Oberon-07z.

```oberon
MODULE Main;
IMPORT Modbus, Values := Modbus.Values, Math, Text, Con := IO.Console;

(* An energy meter keeps its voltage in input registers 0 and 1, as a floating-point number, upper half first. *)
PROCEDURE main(): INTEGER;
VAR meter: Modbus.Connection; v: ARRAY 2 OF INTEGER; status, ignored: INTEGER; volts: REAL;
BEGIN
  status := Modbus.Open(meter, "127.0.0.1:1502");
  IF status = Modbus.Ok THEN status := Modbus.ReadInputRegisters(meter, 0, v) END;
  IF status = Modbus.Ok THEN
    volts := Values.Real32(v[0], v[1]);
    IF Math.IsFinite(volts) THEN ignored := Con.PrintLine(Text.FromReal(volts) + " V") ELSE ignored := Con.PrintLine("the meter has no value") END
  ELSIF status = Modbus.Refused THEN ignored := Con.PrintLine(Modbus.DescribeException(Modbus.ExceptionCode(meter)))
  ELSE ignored := Con.PrintLine(Modbus.Describe(status)) END;
  Modbus.Close(meter);
  RETURN 0
END main;
END Main.
```

Put the address of your device where `127.0.0.1:1502` stands; without a port it is 502. If the meter answers, the program prints its voltage,
such as `230.5 V`, or `the meter has no value` if its sensor is missing. With no device at that address it prints:

```text
no usable connection to the device
```

**Modbus moves real machines. Read this before you write to one:**

- **A write whose answer is missing is uncertain.** The device may have done it, may not have, or may still do it. `MayHaveWritten` tells you when
  that is so. This library never sends a request a second time by itself. See [Writing](#writing).
- **Modbus has no password and no encryption.** Whoever reaches the device can set it, and whoever is in between can change every value on its way.
  Keep the devices in a network of their own, which strangers cannot reach.
- **This library has not been tried with a real device.** It was compared with the MODBUS Application Protocol Specification V1.1b3 and the MODBUS
  Messaging on TCP/IP Implementation Guide V1.0b, and tested against a device that the tests play themselves. The rules of serial lines are in a
  third document, with which `RTUForm` has not been compared. First read something from your device that you know.

## Getting started

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/modbus
gritpack add @oberon/stdlib
```

Then put the program above in `src/main.ob` and run it with `oberon run`.

## Which number is my register?

Registers are counted from 0 on the network, and this library uses those numbers. Many manuals use other ones:

| In the manual | Call | `start` |
| --- | --- | --- |
| 40001 to 49999, holding registers | `ReadHoldingRegisters`, `WriteRegisters`, `WriteRegister` | the number less 40001 |
| 400001 to 465536, the same with six digits | the same | the number less 400001 |
| 30001 to 39999, input registers | `ReadInputRegisters` | the number less 30001 |
| 300001 to 365536, the same with six digits | the same | the number less 300001 |
| 10001 to 19999, discrete inputs | `ReadDiscreteInputs` | the number less 10001 |
| 100001 to 165536, the same with six digits | the same | the number less 100001 |
| 1 to 9999 or 000001 to 065536, coils | `ReadCoils`, `WriteCoil`, `WriteCoils` | the number less 1 |

Count the digits: 40108 is register 107, and 400108 is register 107 too. Some manuals give the number on the network itself, often in hexadecimal;
use that as it is. If all values seem to be shifted by one register, the manual counted from the other end of this rule: add or take off 1.

**Try a guess by reading, never by writing**: read something whose value you know from the display of the device. A wrong guess in a write sets
another register.

## The calls

| Call in `Modbus` | What it does |
| --- | --- |
| `Open(c, address)` | connect, with the defaults |
| `OpenWith(c, address, options)` | connect, with your options |
| `SetUnit(c, unit)` | ask another device behind the same gateway from now on, on the same connection |
| `ReadHoldingRegisters(c, start, values)`, `ReadInputRegisters(c, start, values)` | fill an `ARRAY OF INTEGER`, 1 to 125 registers |
| `ReadCoils(c, start, values)`, `ReadDiscreteInputs(c, start, values)` | fill an `ARRAY OF BOOLEAN`, 1 to 2000 bits |
| `WriteRegister(c, register, value)`, `WriteCoil(c, coil, on)` | write one |
| `WriteRegisters(c, start, values)` | write all of an `ARRAY OF INTEGER`, 1 to 123 |
| `WriteCoils(c, start, values)` | write all of an `ARRAY OF BOOLEAN`, 1 to 1968 |
| `MayHaveWritten(c)` | whether the last call was a write that failed, but may have been done |
| `ExceptionCode(c)`, `DescribeException(number)` | why the device refused the last call |
| `Describe(status)` | a status in words |
| `Close(c)` | end the connection |

The length of the array says how many. It all goes in one request. What does not fit into one request is refused, not split. Whether a device
takes all values at the same moment is up to the device.

The address is a number, `192.168.1.10`, `192.168.1.10:1502` or `[2001:db8::1]:502`; names are not looked up. For options, call `Defaults(o)`, then
change what you need:

| Option | Meaning | Default |
| --- | --- | --- |
| `timeoutMillis` | how long a call may take in all, connecting included, however slowly the bytes come. More than your slowest device needs. In `RTUForm` up to twice as long, see below, and it must be more than `quietMillis`: **for 1500 or less, set `quietMillis` too**. | 3000 |
| `unit` | which device behind the address. 255 suits a device with a TCP address of its own. Behind a gateway to a serial line, **give the number of the device there**, 1 to 247. | 255 |
| `form` | `TCPForm`, or `RTUForm` for a converter that passes on the bytes of the serial line as they are; it needs a `unit` from 1 to 247 | `TCPForm` |
| `quietMillis` | only for `RTUForm`: how long the line must be silent on a new connection before the first request. Less than `timeoutMillis`, or `OpenWith` gives `InvalidOption`; more than the slowest answer takes. | 1500 |
| `echoes` | only for `RTUForm`: `TRUE` if the converter also sends back what it gets | `FALSE` |

### If you have to use RTUForm

Use `TCPForm` if the device or converter offers it. Its answers carry the number of the request. Those of `RTUForm` do not, and that has two
consequences that no library can take away:

- **A very late answer can be taken for the next one**, if both ask the same device for as many values of the same kind. Then register 20 seems to
  hold what register 10 holds, and the status is `Ok`. To prevent it, a new connection listens before the first request, until nothing has come
  for `quietMillis`, and throws away what does. After every failed call there is a new connection. What remains is an answer that comes after that
  silence, while a call waits: nothing tells how old it is. After `Timeout` such an answer is later than `timeoutMillis` and
  `quietMillis` together, counted from its request. After `Lost` and `BadAnswer`, which can come at once, it may be only `quietMillis` late.
  **So make `quietMillis` longer than the slowest answer takes**, and `timeoutMillis` longer still. A second copy of an answer that comes while the
  next call waits can be taken too. For a value that matters, read it twice, with another number of registers the second time: an answer of another
  length is not taken.
- **A line that echoes looks like a device that obeys.** The good answer to `WriteRegister` and `WriteCoil` is the request itself. If the converter
  sends back what it gets, both give `Ok` although no device has answered, and `MayHaveWritten` is `FALSE`. All other calls give `BadAnswer` on such a
  line, so begin with one that reads. If it echoes, set `echoes`; the library then takes away the echo and waits for the true answer.

Waiting for silence does not take time from the answer. A call that has to connect again, as after every failed one, has `timeoutMillis` to connect and
to find the line silent, and then `timeoutMillis` for the request and its answer: **up to twice `timeoutMillis` in all**. If the line does not become
silent in time, the call gives `NoConnection` and has sent nothing.

The default of `quietMillis` is 1500, since a device on a slow line may need about a second for its answer. The cost: `Open`, and a call after a
failed one, wait at least so long. If your device always answers sooner, take a smaller number. `TCPForm` waits for nothing.

## Writing

**First read, then write.** A read shows that you have the right device, unit, form and register, and in `RTUForm` that the line does not echo.
After a write that matters, read the value back, also after `Ok`.

```oberon
MODULE Main;
IMPORT Modbus, Con := IO.Console;

CONST
  Heater = 3;                      (* its number on the serial line, behind a gateway *)
  Setpoint = 40; Wanted = 215;     (* register 40041 in the manual: 21.5 degrees *)

VAR line: Modbus.Connection; options: Modbus.Options; now: ARRAY 1 OF INTEGER; status, ignored: INTEGER; answer: STRING;

PROCEDURE main(): INTEGER;
BEGIN
  Modbus.Defaults(options); options.unit := Heater;
  status := Modbus.OpenWith(line, "127.0.0.1:1502", options);
  IF status = Modbus.Ok THEN status := Modbus.WriteRegister(line, Setpoint, Wanted) END;
  answer := Modbus.Describe(status);
  IF status = Modbus.Ok THEN ignored := Con.PrintLine("set")
  ELSIF ~Modbus.MayHaveWritten(line) THEN ignored := Con.PrintLine("not set: " + answer)
  ELSIF (Modbus.ReadHoldingRegisters(line, Setpoint, now) = Modbus.Ok) & (now[0] = Wanted) THEN ignored := Con.PrintLine("set, but " + answer)
  ELSE ignored := Con.PrintLine("nobody knows, look at the heater: " + answer) END;
  Modbus.Close(line);
  RETURN 0
END main;
END Main.
```

With no device at that address it prints:

```text
not set: no usable connection to the device
```

Give register and value names, as here. The register comes first, then the value. **If they change places, nobody notices**, and the value goes
to another register.

When `MayHaveWritten` is `TRUE`:

- **Do not simply write again.** For a setpoint that is harmless. For "start", "one step further" or "add 10" it may do it twice.
- Read the register, or better, look at what the machine does. The next call connects again by itself.
- The old value there does not prove that nothing will happen: a gateway or a slow device may still have the request before it. Wait, and
  read again.
- Many registers in one request may have been written in part, if the device does not promise otherwise.

## When something goes wrong

| Status | Meaning | Did a write happen? |
| --- | --- | --- |
| `Ok` | done | yes, says the device; in `RTUForm` an echo looks the same for `WriteRegister` and `WriteCoil` |
| `InvalidRange` | too many or no values, or a number outside 0 to 65535 | no, nothing was sent |
| `Closed` | not open | no, nothing was sent |
| `NoConnection` | the device cannot be reached, or in `RTUForm` its line did not become silent in time | no, nothing was sent |
| `Timeout` | no complete answer in time | **perhaps** |
| `Lost` | the connection broke before the answer was complete, or the system can no longer watch it | **perhaps** |
| `BadAnswer` | the answer does not belong to the request, or is damaged | **perhaps** |
| `Refused` | the device refuses; ask `ExceptionCode` | for 1, 2, 3, 6 and 10 no, if the device keeps the rules of Modbus; **perhaps** for all others, such as 4, 5 and 11 |

`MayHaveWritten` is `TRUE` exactly for "perhaps". A careless device may set the first of many registers and then refuse with 2 or 3; if that matters,
read them back. `Open` and `OpenWith` can also return `InvalidAddress`, `InvalidOption`, and `Busy` for a variable that is open already. If the
status is not `Ok`, your arrays are unchanged.

After `NoConnection`, `Timeout`, `Lost` and `BadAnswer` the next call makes a new connection. You need not open it again, unless `Open` itself failed.
A device that closes a quiet connection is no error: the next call notices and connects again before it sends.

In `TCPForm` a late answer, or one that comes twice, is never taken for another one: its number is wrong. If it arrives while a call waits, it is
thrown away, and the call goes on waiting for its own.

## Numbers in registers

A register holds 16 bits. `Modbus.Values` turns registers into other numbers and back:

| From registers | To registers |
| --- | --- |
| `Signed16(register)` | `FromSigned16(value, register)` |
| `Signed32(high, low)`, `Unsigned32(high, low)` | `FromInteger32(value, high, low)` |
| `Real32(high, low)` | `FromReal32(x, high, low)` |

Most devices send the upper half first: `Real32(v[0], v[1])`. If the numbers make no sense, try `Real32(v[1], v[0])`. The calls to registers are
`FALSE` if the number does not fit, and then change nothing.

**A meter whose sensor is missing often sends "not a number"**, and some send infinity. `Real32` hands them on. `Text.FromReal` traps for both, so test
with `Math.IsFinite` first, as the program at the top does.

Many devices keep 23.5 as 235, and the manual says "factor 0.1": `FLT(Values.Signed16(v[0])) / 10.0`.

## Serial lines

This library opens none. A device on a serial line can be reached through a converter to the network. If your program has access to a serial line
of its own, `Modbus.Frames` makes the bytes of requests and takes answers apart, with the checksum. It sends nothing and needs no heap:

```oberon
MODULE Main;
IMPORT Frames := Modbus.Frames, Bytes, Text, Con := IO.Console;

(* Ask device 1 on a serial line for holding register 0, and take its answer apart. *)
VAR r: Frames.Request; values: ARRAY 1 OF INTEGER; request, answer: ARRAY Frames.MaxFrame OF BYTE; part: Bytes.Range;
    length, wanted, exception, status, i, ignored: INTEGER; line: STRING;

(* Here your program reads the next byte from the serial line. This one plays the device. *)
PROCEDURE Receive(at: INTEGER): BYTE;
VAR bytes: ARRAY 7 OF BYTE;
BEGIN bytes[0] := 1; bytes[1] := 3; bytes[2] := 2; bytes[3] := 0; bytes[4] := 235; bytes[5] := 0F8H; bytes[6] := 0BH
RETURN bytes[at]
END Receive;

PROCEDURE main(): INTEGER;
BEGIN
  r.form := Frames.RTU; r.unit := 1; r.function := Frames.ReadHoldingRegisters; r.start := 0; r.count := 1;
  ASSERT(Frames.Encode(r, values, request, length) = Frames.Ok);
  line := "send"; FOR i := 0 TO length - 1 DO line := line + (" " + Text.FromInt(request[i])) END; ignored := Con.PrintLine(line);
  part.start := 0; part.count := 0;
  status := Frames.Decode(r, values, answer, part, wanted, exception);
  WHILE status = Frames.NeedMore DO
    WHILE part.count < wanted DO answer[part.count] := Receive(part.count); INC(part.count) END;
    status := Frames.Decode(r, values, answer, part, wanted, exception)
  END;
  IF status = Frames.Ok THEN ignored := Con.PrintLine("register 0 is " + Text.FromInt(values[0])) END;
  RETURN 0
END main;
END Main.
```

It prints:

```text
send 1 3 0 0 0 1 132 10
register 0 is 235
```

| Call in `Modbus.Frames` | What it does |
| --- | --- |
| `Encode(r, values, dst, length)` | make the bytes of a request. `Ok`, or `BadRequest` for one that cannot be |
| `Decode(r, values, src, part, wanted, exception)` | take the answer apart |

`Decode` gives `NeedMore` until there are `wanted` bytes, then `Ok`, `Exception` if the device refuses, or `BadAnswer`. In the form `TCP` it can also
give `OtherAnswer`: throw these bytes away and collect from the beginning, until your time is over. Your program has to do
five things itself:

- wait until the line is silent before it sends, by throwing away what arrives until nothing has come for a while: when it begins, after
  `BadAnswer`, and after the end of its time limit;
- keep that time limit, since a device may fall silent in the middle;
- take away the echo, if the adapter hands back what you send: as many bytes as you have sent. `Decode` cannot tell an echo from the good answer to
  `WriteRegister` and `WriteCoil`;
- treat a write without a good answer as uncertain, as above;
- read back a write that matters.

## Limits

- It asks; it cannot play a device that others ask.
- One request at a time on a connection. A `Connection` is for one thread of work and must not be copied while it is open.
- Functions 1 to 6, 15 and 16 of Modbus. No message to all devices at once.
- In `RTUForm` a converter for one master. If it passes on what other masters ask, their answers can be taken for yours.
- [LIMITS.md](LIMITS.md) names every number in the code that could be a limit, and why it has its value.

## Running the tests

With Oberon installed as above:

```sh
git clone https://github.com/frogfishio/oberon-modbus
cd oberon-modbus
gritpack sync
oberon run --member tests
oberon run --member tests/network
```

Exit status 0 means that every test passed. A failure names the line that failed. `tests` compares requests and answers with bytes worked out by
hand, changes every byte of an answer, and tries every number of values. `tests/network` starts itself a second time as a device, on a free port
of your own computer. That device also stays silent, hangs up, answers half, too late, twice, byte by byte, or for another unit; the tests
check that each write arrived exactly once.

`tests/standin` checks the quiet time, the echo and the changing of units against a stand-in for `Net.TCP`, which has to take the place of that file of
the standard library. The commands above cannot do that and leave it out.

## Licence

[MIT](LICENSE). Copyright (c) 2026 Alexander R. Croft. Published by Frogfish LLC.
