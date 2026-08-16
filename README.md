# event-index

A small Solidity event index. Call `record(id, data)` to emit an indexed log, then read ids back one page at a time. The contract is self-contained and keeps the storage model deliberately boring: one struct per id, one array for order.

## What it does

- `record(id, data)` stores metadata and emits `Recorded(owner, id, dataHash, timestamp, data)`.
- ids must be non-zero and unique; duplicates revert with `DuplicateId`.
- payload length is bounded by `maxDataLength`, set in the constructor.
- `recordBatch(ids, payloads)` accepts up to 32 ids per call.
- `page(offset)` returns up to `pageSize` ids; past the end it returns an empty array.
- `getRecord(id)` exposes owner, hash, timestamp, payload length, and existence.
- owner-only calls: `setPageSize`, `setMaxDataLength`, `transferOwnership`.

## Usage

```solidity
EventIndex index = new EventIndex(25, 4096);
index.record(42, hex"deadbeef");
uint256[] memory ids = index.page(0);
```

Batch inputs must line up by index. Empty batches, oversized batches, zero ids, duplicate ids, and oversized payloads revert with custom errors.

## Build

```sh
./scripts/compile.sh
```

The script runs `solc --bin --abi` into `build/`. It expects `solc` on PATH; there is no package manager step.

## Caveats

- Every id is stored forever; this is meant for small and medium indexes.
- `page` is offset-based, not cursor-based. New writes can shift the view.
- Payloads are emitted in full, so keep `maxDataLength` sane for the chain you target.
- No upgrade path. Deploy a new index when the event schema changes.

## Checks

Compile with `./scripts/compile.sh`, then point a local chain or a Solidity test runner at the ABI in `build/`.
