// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Event Index
/// @notice Records indexed ids and emits compact events for off-chain indexing.
/// @dev Self-contained, no imports. Page size and payload limits are bounded.
contract EventIndex {
    /// @notice Metadata stored for each recorded id.
    struct Record {
        address owner;
        bytes32 dataHash;
        uint64 timestamp;
        uint32 dataLength;
        bool exists;
    }

    /// @notice Emitted when a new id is recorded.
    /// @param owner Account that submitted the record.
    /// @param id Indexed identifier.
    /// @param dataHash Keccak256 hash of the payload.
    /// @param timestamp Block timestamp at write time.
    /// @param data Original payload.
    event Recorded(
        address indexed owner,
        uint256 indexed id,
        bytes32 indexed dataHash,
        uint64 timestamp,
        bytes data
    );

    /// @notice Emitted when ownership changes.
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @notice Emitted when the page size changes.
    event PageSizeChanged(uint256 indexed previousSize, uint256 indexed newSize);

    /// @notice Emitted when the payload limit changes.
    event MaxDataLengthChanged(uint256 previousLimit, uint256 newLimit);

    /// @notice Thrown when the zero id is supplied.
    error InvalidId(uint256 id);

    /// @notice Thrown when an id has already been recorded.
    error DuplicateId(uint256 id);

    /// @notice Thrown when a payload exceeds the configured limit.
    error DataTooLarge(uint256 actual, uint256 limit);

    /// @notice Thrown when the page size is outside the allowed range.
    error InvalidPageSize(uint256 size);

    /// @notice Thrown when the payload limit is outside the allowed range.
    error InvalidDataLimit(uint256 limit);

    /// @notice Thrown when a batch is empty.
    error EmptyBatch();

    /// @notice Thrown when a batch exceeds the hard cap.
    error BatchTooLarge(uint256 actual, uint256 limit);

    /// @notice Thrown when batch input lengths differ.
    error LengthMismatch(uint256 idsLength, uint256 payloadsLength);

    /// @notice Thrown when a caller is not the owner.
    error Unauthorized(address caller);

    /// @notice Thrown when a zero address is supplied.
    error InvalidOwner(address owner);

    /// @notice Hard cap for a single batch call.
    uint256 public constant MAX_BATCH = 32;

    /// @notice Maximum page size accepted by the contract.
    uint256 public constant MAX_PAGE_SIZE = 100;

    /// @notice Maximum payload limit accepted by the contract.
    uint256 public constant MAX_DATA_LIMIT = 65_535;

    /// @notice Current owner and administrator.
    address public owner;

    /// @notice Number of ids returned by page().
    uint256 public pageSize;

    /// @notice Maximum payload length accepted by record().
    uint256 public maxDataLength;

    /// @notice Number of records submitted by each account.
    mapping(address => uint256) public recordCountByOwner;

    mapping(uint256 => Record) private _records;
    uint256[] private _ids;

    /// @notice Restricts a function to the owner.
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized(msg.sender);
        _;
    }

    /// @notice Creates the index with a page size and payload limit.
    /// @param initialPageSize Number of ids returned per page.
    /// @param initialMaxDataLength Maximum bytes accepted per record.
    constructor(uint256 initialPageSize, uint256 initialMaxDataLength) {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
        _setPageSize(initialPageSize);
        _setMaxDataLength(initialMaxDataLength);
    }

    /// @notice Records an id and emits an indexed event.
    /// @param id Unique identifier to index.
    /// @param data Payload to hash and emit.
    function record(uint256 id, bytes calldata data) external {
        _record(id, data);
    }

    /// @notice Records several ids in one transaction.
    /// @param ids Unique identifiers to index.
    /// @param payloads Payloads aligned by index with ids.
    function recordBatch(uint256[] calldata ids, bytes[] calldata payloads) external {
        uint256 length = ids.length;
        if (length == 0) revert EmptyBatch();
        if (length != payloads.length) revert LengthMismatch(length, payloads.length);
        if (length > MAX_BATCH) revert BatchTooLarge(length, MAX_BATCH);
        for (uint256 i = 0; i < length; i++) {
            _record(ids[i], payloads[i]);
        }
    }

    /// @notice Returns a page of recorded ids.
    /// @param offset Zero-based index into the id list.
    /// @return ids Page of ids, possibly shorter than pageSize at the end.
    function page(uint256 offset) external view returns (uint256[] memory ids) {
        uint256 total = _ids.length;
        if (offset >= total) return new uint256[](0);
        uint256 remaining = total - offset;
        uint256 count = remaining < pageSize ? remaining : pageSize;
        ids = new uint256[](count);
        for (uint256 i = 0; i < count; i++) {
            ids[i] = _ids[offset + i];
        }
    }

    /// @notice Returns stored metadata for an id.
    /// @param id Identifier to inspect.
    function getRecord(uint256 id)
        external
        view
        returns (
            address recordOwner,
            bytes32 dataHash,
            uint64 timestamp,
            uint32 dataLength,
            bool exists
        )
    {
        Record storage entry = _records[id];
        return (entry.owner, entry.dataHash, entry.timestamp, entry.dataLength, entry.exists);
    }

    /// @notice Returns the total number of recorded ids.
    function totalIds() external view returns (uint256) {
        return _ids.length;
    }

    /// @notice Updates the number of ids returned by page().
    /// @param newPageSize New page size, from 1 to MAX_PAGE_SIZE.
    function setPageSize(uint256 newPageSize) external onlyOwner {
        _setPageSize(newPageSize);
    }

    /// @notice Updates the maximum accepted payload length.
    /// @param newLimit New limit, from 1 to MAX_DATA_LIMIT.
    function setMaxDataLength(uint256 newLimit) external onlyOwner {
        _setMaxDataLength(newLimit);
    }

    /// @notice Transfers administration to another account.
    /// @param newOwner Non-zero address that will own the contract.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert InvalidOwner(newOwner);
        address previous = owner;
        owner = newOwner;
        emit OwnershipTransferred(previous, newOwner);
    }

    function _record(uint256 id, bytes memory data) private {
        if (id == 0) revert InvalidId(id);
        if (_records[id].exists) revert DuplicateId(id);
        uint256 length = data.length;
        if (length > maxDataLength) revert DataTooLarge(length, maxDataLength);
        bytes32 dataHash = keccak256(data);
        uint64 timestamp = uint64(block.timestamp);
        _records[id] = Record({
            owner: msg.sender,
            dataHash: dataHash,
            timestamp: timestamp,
            dataLength: uint32(length),
            exists: true
        });
        _ids.push(id);
        recordCountByOwner[msg.sender] += 1;
        emit Recorded(msg.sender, id, dataHash, timestamp, data);
    }

    function _setPageSize(uint256 newPageSize) private {
        if (newPageSize == 0 || newPageSize > MAX_PAGE_SIZE) revert InvalidPageSize(newPageSize);
        uint256 previous = pageSize;
        pageSize = newPageSize;
        emit PageSizeChanged(previous, newPageSize);
    }

    function _setMaxDataLength(uint256 newLimit) private {
        if (newLimit == 0 || newLimit > MAX_DATA_LIMIT) revert InvalidDataLimit(newLimit);
        uint256 previous = maxDataLength;
        maxDataLength = newLimit;
        emit MaxDataLengthChanged(previous, newLimit);
    }
}
