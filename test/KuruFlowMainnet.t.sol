// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console.sol";
import "../src/flow/KuruFlow.sol";

contract KuruFlowMainnetTest is Test {
    KuruFlowRouter public router;

    // Mainnet token addresses
    address constant MAINNET_WMON = address(0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A);
    address constant MAINNET_AUSD = address(0x00000000eFE302BEAA2b3e6e1b18d08D69a9012a);
    
    // Mainnet exchange addresses
    address constant MAINNET_UNIV4_POOL_MANAGER = address(0x188d586Ddcf52439676Ca21A244753fA19F9Ea8e);

    // Test users
    address user1;
    address user2;
    uint256 user1Key;
    uint256 user2Key;

    // Pool type constants (matching router)
    uint8 constant PT_UNIV2 = 0;
    uint8 constant PT_UNIV3 = 1;
    uint8 constant PT_WRAP = 2;
    uint8 constant PT_KURU = 3;
    uint8 constant PT_CRYSTAL = 4;
    uint8 constant PT_CURVE = 5;
    uint8 constant PT_PALINDROME_FI = 6;
    uint8 constant PT_LIQUIDITY_BOOK = 7;
    uint8 constant PT_UNIV4 = 8;

    // Opcode constants
    uint8 constant OP_PROCESS_ROUTER_ERC20 = 0x01;
    uint8 constant OP_PROCESS_USER_ERC20 = 0x02;
    uint8 constant OP_PROCESS_NATIVE = 0x03;
    uint8 constant OP_PROCESS_ONE_POOL = 0x04;
    uint8 constant OP_APPLY_PERMIT = 0x05;

    function setUp() public {
        vm.createSelectFork(vm.envString("MONAD_RPC_URL"));

        // Create test users
        (user1, user1Key) = makeAddrAndKey("user1");
        (user2, user2Key) = makeAddrAndKey("user2");

        // Deploy router with mainnet WMON
        router = new KuruFlowRouter(MAINNET_WMON);

        // Setup initial balances for testing
        _setupBalances();
    }

    function _setupBalances() internal {
        // Give users some native MON
        vm.deal(user1, 100 ether);
        vm.deal(user2, 100 ether);

        // Deal WMON to users (don't adjust total supply - token has non-standard storage)
        deal(MAINNET_WMON, user1, 50 ether);
        deal(MAINNET_WMON, user2, 25 ether);

        // Deal AUSD to users (don't adjust total supply - token has non-standard storage)
        // deal(MAINNET_AUSD, user1, 10000 ether);
        // deal(MAINNET_AUSD, user2, 5000 ether);
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  UNISWAP V4 TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testUniV4ForkMONToAUSD() public {
        vm.startPrank(user1);

        // Native MON -> AUSD using UniV4
        address managerAddr = MAINNET_UNIV4_POOL_MANAGER;
        // Native currency in V4 is usually address(0)
        address currency0 = address(0); 
        address currency1 = MAINNET_AUSD;
        
        bytes memory hookData = new bytes(0);
        
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_UNIV4,
            managerAddr,
            currency0, // currency0
            currency1, // currency1
            uint24(500), // fee (from slot0: lpFee = 500)
            uint24(1), // tickSpacing (0.05% fee tier uses tick spacing of 10)
            address(0), // hooks
            hookData
        );
        
        vm.deal(user1, 10 ether);
        uint256 ausdBefore = IERC20(currency1).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            currency1,
            0,
            program
        );

        uint256 ausdAfter = IERC20(currency1).balanceOf(user1);
        console.log("AUSD received:", ausdAfter - ausdBefore);
        assertGt(ausdAfter, ausdBefore, "Should receive AUSD");

        vm.stopPrank();
    }

    function testUniV4ForkMONToAUSDToMON() public {
        vm.startPrank(user1);

        // Two separate swaps: MON -> AUSD, then AUSD -> MON
        address managerAddr = MAINNET_UNIV4_POOL_MANAGER;
        address currency0 = address(0); 
        address currency1 = MAINNET_AUSD;
        
        bytes memory hookData = new bytes(0);
        
        uint256 monBefore = user1.balance;
        uint256 amountIn = 1 ether;
        
        // First swap: MON -> AUSD
        bytes memory program1 = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1), // 1 pool
            uint16(65535), // 100% to pool
            PT_UNIV4,
            managerAddr,
            currency0, // currency0 (MON)
            currency1, // currency1 (AUSD)
            uint24(500), // fee
            uint24(1), // tickSpacing
            address(0), // hooks
            hookData
        );
        
        router.executeRoute{value: amountIn}(
            address(0), // tokenIn (native MON)
            amountIn,
            currency1, // tokenOut (AUSD)
            0, // minAmountOut
            program1
        );
        
        uint256 ausdReceived = IERC20(currency1).balanceOf(user1);
        console.log("AUSD received from first swap:", ausdReceived);
        assertGt(ausdReceived, 0, "Should receive AUSD from first swap");
        
        // Second swap: AUSD -> MON
        IERC20(currency1).approve(address(router), ausdReceived);
        
        bytes memory program2 = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            currency1, // tokenIn = AUSD
            uint8(1), // 1 pool
            uint16(65535), // 100% to pool
            PT_UNIV4,
            managerAddr,
            currency0, // currency0 (MON)
            currency1, // currency1 (AUSD)
            uint24(500), // fee
            uint24(1), // tickSpacing
            address(0), // hooks
            hookData
        );
        
        router.executeRoute(
            currency1, // tokenIn (AUSD)
            ausdReceived,
            address(0), // tokenOut (native MON)
            0, // minAmountOut
            program2
        );

        uint256 monAfter = user1.balance;
        
        console.log("MON sent:", amountIn);
        console.log("MON received:", monAfter + amountIn - monBefore);
        console.log("Net MON change:", int256(monAfter) - int256(monBefore));
        
        // Should get back less MON due to fees (but should still receive some)
        assertLt(monAfter, monBefore, "Should have net loss due to swap fees");
        uint256 netLoss = monBefore - monAfter;
        assertLt(netLoss, amountIn, "Should receive some MON back (loss < input)");
        
        // Verify fees are reasonable (loss should be < 1% of input for 0.05% fee tier)
        uint256 maxExpectedLoss = (amountIn * 100) / 10000; // 1% max
        assertLt(netLoss, maxExpectedLoss, "Fee loss should be reasonable");

        vm.stopPrank();
    }
}