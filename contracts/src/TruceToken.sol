// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IAntiPvPController} from "./interfaces/IAntiPvPController.sol";

/// @title TruceToken
/// @notice Fixed-supply TRUCE ERC-20. No mint function exists after construction.
///         Each wallet stores a balance-weighted acquisition timestamp used by the
///         anti-PvP exit fee. Initial distribution is a one-shot transfer performed
///         by the deployer before trading opens; afterwards the deployer has no
///         token privileges.
contract TruceToken is ERC20 {
    uint256 public constant MAX_SUPPLY = 1_000_000_000 ether;

    uint256 public constant COMMUNITY_ALLOCATION = 450_000_000 ether;
    uint256 public constant LIQUIDITY_ALLOCATION = 200_000_000 ether;
    uint256 public constant FOUNDER_ALLOCATION = 150_000_000 ether;
    uint256 public constant STAKING_ALLOCATION = 100_000_000 ether;
    uint256 public constant PUBLIC_GOODS_ALLOCATION = 100_000_000 ether;

    address public immutable distributor;

    address public controller;
    bool public controllerBound;
    bool public distributed;
    bool public protocolSealed;

    mapping(address => uint256) public weightedAcquisitionTime;
    mapping(address => bool) public isProtocol;

    bool private _feeTransfer;
    address private _forcedRecipient;
    uint256 private _forcedAcquisition;
    uint256 private _updateLock;

    error AlreadyDistributed();
    error NotDistributor();
    error ZeroAddress();
    error ControllerAlreadyBound();
    error NotControllerBinder();
    error ProtocolAlreadySealed();
    error NotProtocol();
    error TradingRestricted();
    error DistributionIncomplete();
    error ReentrantUpdate();

    event Distributed(
        address community,
        address liquidity,
        address founderVault,
        address staking,
        address publicGoods
    );
    event ControllerBound(address indexed controller);
    event ProtocolSenderSet(address indexed account, bool allowed);
    event ProtocolSealed();

    constructor() ERC20("Truce", "TRUCE") {
        distributor = msg.sender;
        _mint(msg.sender, MAX_SUPPLY);
        weightedAcquisitionTime[msg.sender] = block.timestamp;
    }

    /// @notice One-shot genesis distribution. Callable only by the deployer, only once.
    function distribute(
        address community,
        address liquidity,
        address founderVault,
        address staking,
        address publicGoods
    ) external {
        if (msg.sender != distributor) revert NotDistributor();
        if (distributed) revert AlreadyDistributed();
        if (
            community == address(0) || liquidity == address(0) || founderVault == address(0)
                || staking == address(0) || publicGoods == address(0)
        ) revert ZeroAddress();

        distributed = true;

        _transfer(msg.sender, community, COMMUNITY_ALLOCATION);
        _transfer(msg.sender, liquidity, LIQUIDITY_ALLOCATION);
        _transfer(msg.sender, founderVault, FOUNDER_ALLOCATION);
        _transfer(msg.sender, staking, STAKING_ALLOCATION);
        _transfer(msg.sender, publicGoods, PUBLIC_GOODS_ALLOCATION);

        if (balanceOf(msg.sender) != 0) revert DistributionIncomplete();

        emit Distributed(community, liquidity, founderVault, staking, publicGoods);
    }

    /// @notice Bind the anti-PvP controller. One shot, deployer only, before seal.
    function bindController(address controller_) external {
        if (msg.sender != distributor) revert NotControllerBinder();
        if (controllerBound) revert ControllerAlreadyBound();
        if (controller_ == address(0)) revert ZeroAddress();
        controller = controller_;
        controllerBound = true;
        emit ControllerBound(controller_);
    }

    /// @notice Mark protocol contracts that may return tokens without resetting hold time.
    function setProtocol(address account, bool allowed) external {
        if (msg.sender != distributor) revert NotDistributor();
        if (protocolSealed) revert ProtocolAlreadySealed();
        if (account == address(0)) revert ZeroAddress();
        isProtocol[account] = allowed;
        emit ProtocolSenderSet(account, allowed);
    }

    /// @notice Permanently disable distributor configuration.
    function sealProtocol() external {
        if (msg.sender != distributor) revert NotDistributor();
        if (!distributed || !controllerBound) revert DistributionIncomplete();
        protocolSealed = true;
        emit ProtocolSealed();
    }

    /// @notice Seconds since this wallet's weighted-average acquisition time.
    function holdDuration(address account) public view returns (uint256) {
        uint256 acquired = weightedAcquisitionTime[account];
        if (acquired == 0 || balanceOf(account) == 0) return 0;
        if (block.timestamp <= acquired) return 0;
        return block.timestamp - acquired;
    }

    /// @notice Protocol contracts return tokens while preserving a recorded acquisition time.
    function protocolTransfer(address to, uint256 amount, uint256 acquisitionTime) external {
        if (!isProtocol[msg.sender]) revert NotProtocol();
        if (to == address(0)) revert ZeroAddress();
        _forcedRecipient = to;
        _forcedAcquisition = acquisitionTime == 0 ? block.timestamp : acquisitionTime;
        _transfer(msg.sender, to, amount);
        _forcedRecipient = address(0);
        _forcedAcquisition = 0;
    }

    function _update(address from, address to, uint256 value) internal override {
        // Nested token moves during fee settlement skip a second fee and reuse the lock.
        if (_feeTransfer || _updateLock == 1) {
            uint256 nestedFromBefore = from == address(0) ? 0 : balanceOf(from);
            uint256 nestedToBefore = to == address(0) ? 0 : balanceOf(to);
            super._update(from, to, value);
            if (!_feeTransfer) {
                _recordAcquisition(from, to, value, nestedFromBefore, nestedToBefore);
            }
            return;
        }

        _updateLock = 1;

        if (
            controllerBound && from != address(0) && to != address(0) && _forcedRecipient == address(0)
        ) {
            uint256 fee = IAntiPvPController(controller).enforceTransfer(from, to, value);
            if (fee > 0) {
                if (fee >= value) revert TradingRestricted();
                _feeTransfer = true;
                super._update(from, controller, fee);
                _feeTransfer = false;
                IAntiPvPController(controller).distributeFee(fee);
                value -= fee;
            }
        }

        uint256 fromBalanceBefore = from == address(0) ? 0 : balanceOf(from);
        uint256 toBalanceBefore = to == address(0) ? 0 : balanceOf(to);

        super._update(from, to, value);
        _recordAcquisition(from, to, value, fromBalanceBefore, toBalanceBefore);
        _updateLock = 0;
    }

    function _recordAcquisition(
        address from,
        address to,
        uint256 value,
        uint256 fromBalanceBefore,
        uint256 toBalanceBefore
    ) private {
        if (to == address(0) || value == 0) {
            if (from != address(0) && balanceOf(from) == 0) {
                weightedAcquisitionTime[from] = 0;
            }
            return;
        }

        uint256 incomingTime;
        if (to == _forcedRecipient && _forcedAcquisition != 0) {
            incomingTime = _forcedAcquisition;
        } else if (from == address(0)) {
            incomingTime = block.timestamp;
        } else {
            incomingTime = block.timestamp;
        }

        uint256 newBalance = toBalanceBefore + value;
        if (toBalanceBefore == 0 || weightedAcquisitionTime[to] == 0) {
            weightedAcquisitionTime[to] = incomingTime;
        } else {
            weightedAcquisitionTime[to] =
                (toBalanceBefore * weightedAcquisitionTime[to] + value * incomingTime) / newBalance;
        }

        if (from != address(0) && fromBalanceBefore == value) {
            weightedAcquisitionTime[from] = 0;
        }
    }
}
