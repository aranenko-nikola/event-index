# Storage notes

`EventIndex` keeps two pieces of state that grow:

- `_ids` is an append-only `uint256[]` used by `page(offset)`.
- `_records` maps each id to a small struct: owner, hash, timestamp, payload length, exists flag.

## Cost shape

- `record` writes one new struct slot plus one array slot.
- `recordBatch` amortizes transaction overhead but still pays per id.
- `page` is a view call; it copies at most `pageSize` ids into memory.
- `getRecord` reads one struct and does not touch the id array.

## Bounds

- ids are unique. Re-recording the same id reverts, so the index never has duplicate entries.
- `pageSize` is capped at 100. The default comes from the constructor.
- `maxDataLength` is capped at 65,535 bytes and applies before hashing.
- `recordBatch` is capped at 32 ids to keep a single call predictable.

## Page edges

- `page(offset)` with `offset >= totalIds()` returns an empty `uint256[]`.
- The last page is shorter than `pageSize` when the remaining count is smaller.
- Offsets are element indexes into `_ids`, not byte offsets.

## Tradeoff

Offset pagination is simple but not stable under concurrent writes. If you need stable cursors, index the emitted events off-chain and keep this contract as the write log.
