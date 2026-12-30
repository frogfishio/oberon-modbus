# Limits

## fixed-by-the-standard
- Value: 1, 2, 3, 8, 123, 125, 247, 255, 260, 502, 1968, 2000, 65535, 65536, 8388608, 2139095040, 2147483648, 4294967295
- Why: Modbus counts registers and bits with 16 bits and gives a request 253 bytes for function and values. So one answer holds 125 registers or
  2000 bits, one request 123 or 1968, and a frame over TCP at most 260 bytes. A serial line has devices 1 to 247. Port 502 belongs to Modbus.
  The heads of 3 and 8 bytes, the 8 bits of a byte, the reasons 1 to 3, and how numbers of 32 bits are laid out (IEEE 754) are fixed too.
  With other numbers no device would answer, or the result would be wrong. The numbers of Modbus were compared with the MODBUS Application Protocol
  Specification V1.1b3 (sections 4.1, 4.4, 6 and 7) and the MODBUS Messaging on TCP/IP Implementation Guide V1.0b (sections 3.1.3 and 4.4.1).
  The checksum of serial lines comes from general knowledge: it is in a third document, with which it has not been compared.
- At the limit: `InvalidRange`, `InvalidOption` or `BadRequest`, and nothing is sent. For more values make several calls.

## default-times
- Value: 3000, 1500
- Why: milliseconds. `timeoutMillis` is 3000, since a device on a slow serial line behind a converter needs up to about a second, and a person in
  front of a screen waits this long. `quietMillis`, only for `RTUForm`, is 1500, more than that second: after an early `BadAnswer` or `Lost` the
  answer to the failed call may still be on its way, and it has to arrive in the quiet time, or it could become the value of the next call. The
  cost is that `Open`, and a call after a failed one, wait at least 1500 in `RTUForm`; `TCPForm` waits for nothing. How late a device begins to
  answer nobody can know in advance; for a slower one 1500 is too little. Both are only the defaults of options.
- At the limit: `Timeout`, or `NoConnection` while connecting. What arrives in the quiet time is thrown away, and that time begins anew; if the line
  does not become silent within `timeoutMillis`, connecting included, the call gives `NoConnection` and sends nothing. After the silence the request
  and its answer have the whole `timeoutMillis` again, so a call that connects again in `RTUForm` can take up to twice as long. An old answer that
  comes after the silence, while a call waits, can be taken for the answer to that call, however late it is: after `Timeout` one that is later than
  both times together, after `Lost` and `BadAnswer` perhaps one that is only `quietMillis` late. `OpenWith` gives
  `InvalidOption` for `RTUForm` if `quietMillis` is not less than `timeoutMillis`: whoever sets `timeoutMillis` to 1500 or less sets both.

## longest-wait
- Value: 2147483647
- Why: milliseconds. Oberon hands a wait to the system as a number of milliseconds with 32 bits. That is more than 24 days for one answer.
- At the limit: `OpenWith` gives `InvalidOption` for a larger `timeoutMillis`.
