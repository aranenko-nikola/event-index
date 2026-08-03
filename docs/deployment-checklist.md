# Deployment checklist

1. Pick `initialPageSize` for the expected read pattern. 20-50 is usually enough.
2. Pick `initialMaxDataLength` for the largest payload you actually need. Smaller is cheaper.
3. Compile with `./scripts/compile.sh` and confirm `build/EventIndex.abi` exists.
4. Deploy `EventIndex` with the two constructor values.
5. Call `record` with a small payload and verify the `Recorded` event fields.
6. Call `page(0)` and confirm the returned id matches the write.
7. Transfer ownership to the operations address when the deployer is only a setup key.
8. Record the deployment block so the off-chain indexer starts at the right place.

## Admin follow-up

- `setPageSize` only changes the read window; it does not migrate data.
- `setMaxDataLength` affects future writes only.
- `transferOwnership` reverts for the zero address.
