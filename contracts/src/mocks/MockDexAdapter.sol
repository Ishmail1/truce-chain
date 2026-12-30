// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IDexAdapter} from "../interfaces/IDexAdapter.sol";

/// @notice Local volatile-pool stand-in used when Aerodrome is not on the chain
///         (unit tests, Anvil, Base Sepolia).
contract MockLpToken is ERC20 {
    address public immutable pool;

    constructor(address pool_) ERC20("Truce Mock LP", "TMLP") {
        pool = pool_;
    }

    function mint(address to, uint256 amount) external {
        require(msg.sender == pool, "pool");
        _mint(to, amount);
    }
}

contract MockVolatilePool {
    IERC20 public immutable token;
    MockLpToken public lp;
    uint256 public reserveToken;
    uint256 public reserveEth;

    constructor(address token_) {
        token = IERC20(token_);
        lp = new MockLpToken(address(this));
    }

    function seed(uint256 tokenAmount, address lpRecipient) external payable returns (uint256 liquidity) {
        require(token.transferFrom(msg.sender, address(this), tokenAmount), "pull");
        reserveToken += tokenAmount;
        reserveEth += msg.value;
        liquidity = _sqrt(tokenAmount * msg.value);
        require(liquidity > 0, "liq");
        lp.mint(lpRecipient, liquidity);
    }

    function buy(address to, uint256 tokenOut) external payable {
        require(tokenOut > 0 && tokenOut < reserveToken, "out");
        uint256 ethIn = (reserveEth * tokenOut) / (reserveToken - tokenOut) + 1;
        require(msg.value >= ethIn, "eth");
        reserveToken -= tokenOut;
        reserveEth += ethIn;
        require(token.transfer(to, tokenOut), "buy");
        if (msg.value > ethIn) {
            (bool ok,) = msg.sender.call{value: msg.value - ethIn}("");
            require(ok, "refund");
        }
    }

    function sell(address from, uint256 tokenIn, address payable to) external returns (uint256 ethOut) {
        uint256 beforeBal = token.balanceOf(address(this));
        require(from == msg.sender, "seller");
        require(token.transferFrom(from, address(this), tokenIn), "sell");
        uint256 received = token.balanceOf(address(this)) - beforeBal;
        require(received > 0, "fot");
        ethOut = (reserveEth * received) / (reserveToken + received);
        require(ethOut > 0 && ethOut < reserveEth, "ethOut");
        reserveToken += received;
        reserveEth -= ethOut;
        (bool ok,) = to.call{value: ethOut}("");
        require(ok, "pay");
    }

    function _sqrt(uint256 x) private pure returns (uint256 y) {
        if (x == 0) return 0;
        uint256 z = (x + 1) / 2;
        y = x;
        while (z < y) {
            y = z;
            z = (x / z + z) / 2;
        }
    }

    receive() external payable {}
}

contract MockDexAdapter is IDexAdapter {
    address public locker;
    mapping(address => address) public poolOf;
    mapping(address => address) public lpOf;

    error ZeroAddress();
    error ZeroAmount();
    error LockerAlreadyBound();
    error NotLocker();

    function bindLocker(address locker_) external {
        if (locker_ == address(0)) revert ZeroAddress();
        if (locker != address(0)) revert LockerAlreadyBound();
        locker = locker_;
    }

    function router() external view returns (address) {
        return address(this);
    }

    function factory() external view returns (address) {
        return address(this);
    }

    function weth() external pure returns (address) {
        return address(0);
    }

    function poolFor(address token) external view returns (address) {
        return poolOf[token];
    }

    function seedLiquidity(address token, uint256 tokenAmount, address lpRecipient)
        external
        payable
        returns (address pool, address lpToken, uint256 lpAmount, uint256 tokenUsed, uint256 ethUsed)
    {
        if (msg.sender != locker) revert NotLocker();
        if (token == address(0) || lpRecipient == address(0)) revert ZeroAddress();
        if (tokenAmount == 0 || msg.value == 0) revert ZeroAmount();

        MockVolatilePool p = MockVolatilePool(payable(poolOf[token]));
        if (address(p) == address(0)) {
            p = new MockVolatilePool(token);
            poolOf[token] = address(p);
            lpOf[token] = address(p.lp());
        }

        require(IERC20(token).transferFrom(msg.sender, address(this), tokenAmount), "pull");
        require(IERC20(token).approve(address(p), tokenAmount), "approve");
        lpAmount = p.seed{value: msg.value}(tokenAmount, lpRecipient);

        pool = address(p);
        lpToken = address(p.lp());
        tokenUsed = tokenAmount;
        ethUsed = msg.value;
        emit PoolSeeded(token, pool, lpToken, tokenUsed, ethUsed, lpAmount);
    }

    receive() external payable {}
}
