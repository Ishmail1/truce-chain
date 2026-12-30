// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {MerkleAirdrop} from "../src/MerkleAirdrop.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";

contract MerkleAirdropTest is Test {
    MockERC20 token;
    MerkleAirdrop airdrop;

    address owner = address(0xB0B);
    address community = address(0xC0);
    address alice = address(0xA11CE);
    address bob = address(0xB0B1);
    address carol = address(0xCA201);

    uint256 constant ALICE_AMOUNT = 100 ether;
    uint256 constant BOB_AMOUNT = 50 ether;
    uint256 constant CAROL_AMOUNT = 25 ether;

    bytes32 root;
    bytes32 aliceLeaf;
    bytes32 bobLeaf;
    bytes32 carolLeaf;
    uint256 deadline;

    function setUp() public {
        vm.warp(1_800_000_000);
        deadline = block.timestamp + 7 days;

        token = new MockERC20("Truce", "TRUCE", 1_000 ether, address(this));

        aliceLeaf = _leaf(alice, ALICE_AMOUNT);
        bobLeaf = _leaf(bob, BOB_AMOUNT);
        carolLeaf = _leaf(carol, CAROL_AMOUNT);
        root = _root(aliceLeaf, bobLeaf, carolLeaf);

        airdrop = new MerkleAirdrop(address(token), root, deadline, owner, community);
        token.transfer(address(airdrop), ALICE_AMOUNT + BOB_AMOUNT + CAROL_AMOUNT);
    }

    function test_ClaimPaysOnceWithValidProof() public {
        bytes32[] memory proof = _proofForAlice();
        vm.prank(alice);
        airdrop.claim(ALICE_AMOUNT, proof);

        assertEq(token.balanceOf(alice), ALICE_AMOUNT);
        assertTrue(airdrop.claimed(alice));
        assertEq(airdrop.totalClaimed(), ALICE_AMOUNT);

        vm.prank(alice);
        vm.expectRevert(MerkleAirdrop.AlreadyClaimed.selector);
        airdrop.claim(ALICE_AMOUNT, proof);
    }

    function test_RejectsInvalidProofAndWrongAmount() public {
        bytes32[] memory proof = _proofForAlice();
        vm.prank(bob);
        vm.expectRevert(MerkleAirdrop.InvalidProof.selector);
        airdrop.claim(ALICE_AMOUNT, proof);

        vm.prank(alice);
        vm.expectRevert(MerkleAirdrop.InvalidProof.selector);
        airdrop.claim(ALICE_AMOUNT + 1, proof);
    }

    function test_ClaimClosesAtDeadline() public {
        vm.warp(deadline);
        bytes32[] memory proof = _proofForAlice();
        vm.prank(alice);
        vm.expectRevert(MerkleAirdrop.ClaimClosed.selector);
        airdrop.claim(ALICE_AMOUNT, proof);
    }

    function test_SweepOnlyOwnerAfterDeadline() public {
        vm.prank(alice);
        airdrop.claim(ALICE_AMOUNT, _proofForAlice());

        vm.prank(owner);
        vm.expectRevert(MerkleAirdrop.DeadlineActive.selector);
        airdrop.sweep();

        vm.warp(deadline);
        vm.prank(alice);
        vm.expectRevert(MerkleAirdrop.NotOwner.selector);
        airdrop.sweep();

        uint256 remaining = token.balanceOf(address(airdrop));
        vm.prank(owner);
        airdrop.sweep();
        assertEq(token.balanceOf(community), remaining);
        assertEq(token.balanceOf(address(airdrop)), 0);
        assertTrue(airdrop.swept());

        vm.prank(owner);
        vm.expectRevert(MerkleAirdrop.AlreadySwept.selector);
        airdrop.sweep();
    }

    function test_OwnerHasNoOtherAdminPath() public {
        (bool okRoot,) = address(airdrop).call(abi.encodeWithSignature("setMerkleRoot(bytes32)", bytes32(uint256(1))));
        (bool okOwner,) = address(airdrop).call(abi.encodeWithSignature("transferOwnership(address)", alice));
        (bool okRescue,) =
            address(airdrop).call(abi.encodeWithSignature("rescue(address,uint256)", address(token), 1));
        assertFalse(okRoot);
        assertFalse(okOwner);
        assertFalse(okRescue);
        assertEq(airdrop.owner(), owner);
        assertEq(airdrop.communityPool(), community);
        assertEq(airdrop.merkleRoot(), root);
    }

    function _leaf(address account, uint256 amount) internal pure returns (bytes32) {
        return keccak256(bytes.concat(keccak256(abi.encode(account, amount))));
    }

    function _hashPair(bytes32 a, bytes32 b) internal pure returns (bytes32) {
        return a < b ? keccak256(abi.encodePacked(a, b)) : keccak256(abi.encodePacked(b, a));
    }

    function _root(bytes32 a, bytes32 b, bytes32 c) internal pure returns (bytes32) {
        bytes32 left = _hashPair(a, b);
        return _hashPair(left, c);
    }

    function _proofForAlice() internal view returns (bytes32[] memory proof) {
        proof = new bytes32[](2);
        proof[0] = bobLeaf;
        proof[1] = carolLeaf;
    }
}
