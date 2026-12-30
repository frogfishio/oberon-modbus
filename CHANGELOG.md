# Changelog

## 1.0.0

- The first version: a client for Modbus over TCP that never sends a request twice and tells when a write may have been done without an answer.
- For converters that pass on the bytes of a serial line: a new connection listens until the line is silent, and an echo can be taken away.
- Numbers of 16 and 32 bits in registers.
- The frames alone, in the forms TCP and RTU, for programs without a heap.
