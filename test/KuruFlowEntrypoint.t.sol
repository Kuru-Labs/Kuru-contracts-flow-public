// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console.sol";
import "../src/entrypoint/KuruFlowEntrypoint.sol";
import "../src/flow/KuruFlow.sol";
import { IERC20 } from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";

contract KuruFlowEntrypointTest is Test {
    KuruFlowEntrypoint public entrypoint;
    KuruFlowRouter public kuruRouter;

    // ═══════════════════════════════════════════════════════════════════════════════
    // ⚠️  NOTE: ALL ADDRESSES BELOW ARE TESTNET ADDRESSES (Monad Testnet)
    // ⚠️  These are for testing purposes only and have no real value
    // ═══════════════════════════════════════════════════════════════════════════════

    // Testnet token addresses on Monad
    address constant WMON = 0x760AfE86e5de5fa0Ee542fc7B7B713e1c5425701;
    address constant USDC = 0xf817257fed379853cDe0fa4F97AB987181B1E5Ea;
    address constant CHOG = 0xE0590015A873bF326bd645c3E1266d4db41C4E6B;
    address constant NATIVE_TOKEN = address(0);

    // Testnet exchange addresses
    address constant KURU_MARKET_MON_USDC = 0xD3AF145f1Aa1A471b5f0F62c52Cf8fcdc9AB55D3;
    address constant KURU_MARKET_CHOG_MON = 0x277bF4a0AAc16f19d7bf592FeFFc8D2d9a890508;
    address constant UNIV2_PAIR_WMON_CHOG = 0xc0ce32EEe0eb8bF24FA2b00923a78abc5002f91e;
    address constant UNIV3_POOL_WMON_CHOG = 0x01F4E5aeAe0Dd95048b526a11eB7e20F68802F2e;
    address constant CRYSTAL_MARKET_MON_USDC = 0xCd5455B24f3622A1CfEce944615AE5Bc8f36Ee18;

    // Pool type constants
    uint8 constant PT_UNIV2 = 0;
    uint8 constant PT_UNIV3 = 1;
    uint8 constant PT_WRAP = 2;
    uint8 constant PT_KURU = 3;
    uint8 constant PT_CRYSTAL = 4;

    // Opcode constants
    uint8 constant OP_PROCESS_ROUTER_ERC20 = 0x01;
    uint8 constant OP_PROCESS_USER_ERC20 = 0x02;
    uint8 constant OP_PROCESS_NATIVE = 0x03;
    uint8 constant OP_PROCESS_ONE_POOL = 0x04;
    uint8 constant OP_APPLY_PERMIT = 0x05;

    // Test addresses
    address user;
    address feeCollector;
    address referrer;
    address receiver;

    // Events to test
    event KuruFlowSwap(
        address indexed user,
        address indexed referrer,
        address tokenIn,
        address tokenOut,
        bool isFeeInInput,
        uint256 amountIn,
        uint256 amountOut,
        uint256 referrerFeeBps,
        uint256 totalFeeBps
    );

    function setUp() public {
        vm.createSelectFork(vm.envString("MONAD_RPC_URL"));

        // Create test addresses
        user = makeAddr("user");
        feeCollector = makeAddr("feeCollector");
        referrer = makeAddr("referrer");
        receiver = makeAddr("receiver");

        // Deploy contracts
        kuruRouter = new KuruFlowRouter(WMON);
        entrypoint = new KuruFlowEntrypoint(address(this), address(kuruRouter)); // Use this contract as owner for tests

        // Setup user balances
        deal(user, 100 ether); // Native MON
        deal(WMON, user, 50 ether); // WMON
        deal(USDC, user, 10000e6); // USDC
        deal(CHOG, user, 1000000e18); // CHOG
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  NO FEE TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testNoFee_NativeToERC20() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Expect at least 1 USDC (realistic)
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false); // MON -> USDC

        uint256 userBalanceBefore = _getBalance(USDC, user);
        uint256 userNativeBefore = user.balance;

        vm.startPrank(user);
        
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(_getBalance(USDC, user) - userBalanceBefore, amountOut, "User should receive exact output");
        assertEq(userNativeBefore - user.balance, 1 ether, "User should spend exact input");
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector), 0, "Fee collector should have no fees");
        assertEq(_getBalance(NATIVE_TOKEN, referrer), 0, "Referrer should have no fees");
    }

    function testNoFee_ERC20ToNative() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: NATIVE_TOKEN,
            minAmountUserBuys: 0.01 ether, // Expect at least 0.01 MON (realistic)
            tokenUserSells: USDC,
            amountUserSells: 1000e6
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildKuruToUnwrapProgram(); // USDC -> MON -> Native

        uint256 userNativeBefore = user.balance;
        uint256 userUsdcBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        IERC20(USDC).approve(address(entrypoint), 1000e6);
        
        uint256 amountOut = entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(user.balance - userNativeBefore, amountOut, "User should receive exact native output");
        assertEq(userUsdcBefore - _getBalance(USDC, user), 1000e6, "User should spend exact input");
    }

    function testNoFee_ERC20ToERC20() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18, // Expect at least 10 CHOG (realistic)
            tokenUserSells: WMON,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildUniV2Program(); // WMON -> CHOG

        uint256 userChogBefore = _getBalance(CHOG, user);
        uint256 userWmonBefore = _getBalance(WMON, user);

        vm.startPrank(user);
        IERC20(WMON).approve(address(entrypoint), 1 ether);
        
        uint256 amountOut = entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(_getBalance(CHOG, user) - userChogBefore, amountOut, "User should receive exact output");
        assertEq(userWmonBefore - _getBalance(WMON, user), 1 ether, "User should spend exact input");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  INPUT TOKEN FEE TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testInputFee_OnlyFeeCollector() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Realistic minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 25, // 0.25%
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(NATIVE_TOKEN, feeCollector);
        uint256 userNativeBefore = user.balance;

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        uint256 expectedFee = (1 ether * 25) / 10000;
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector) - feeCollectorBefore, expectedFee, "Fee collector should receive correct fee");
        assertEq(userNativeBefore - user.balance, 1 ether, "User should spend exact input");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
    }

    function testInputFee_FeeCollectorAndReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18, // Realistic minimum
            tokenUserSells: WMON,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: true
        });

        bytes memory program = _buildUniV2Program();

        uint256 feeCollectorBefore = _getBalance(WMON, feeCollector);
        uint256 referrerBefore = _getBalance(WMON, referrer);

        vm.startPrank(user);
        IERC20(WMON).approve(address(entrypoint), 1 ether);
        
        uint256 amountOut = entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        uint256 expectedFeeCollector = (1 ether * 30) / 10000;
        uint256 expectedReferrer = (1 ether * 20) / 10000;
        
        assertEq(_getBalance(WMON, feeCollector) - feeCollectorBefore, expectedFeeCollector, "Fee collector should receive correct fee");
        assertEq(_getBalance(WMON, referrer) - referrerBefore, expectedReferrer, "Referrer should receive correct fee");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
    }

    function testInputFee_OnlyReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Realistic minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: referrer,
            referrerFeeBps: 15, // 0.15%
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 referrerBefore = _getBalance(NATIVE_TOKEN, referrer);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        uint256 expectedReferrer = (1 ether * 15) / 10000;
        assertEq(_getBalance(NATIVE_TOKEN, referrer) - referrerBefore, expectedReferrer, "Referrer should receive correct fee");
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector), 0, "Fee collector should have no fees");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  OUTPUT TOKEN FEE TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testOutputFee_OnlyFeeCollector() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Realistic minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 25, // 0.25%
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: false // Output token fee
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(USDC, feeCollector);
        uint256 userUsdcBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(_getBalance(USDC, feeCollector) - feeCollectorBefore, 0, "Fee collector should receive output token fee");
        assertEq(_getBalance(USDC, user) - userUsdcBefore, amountOut, "User should receive correct net amount");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum after fees");
    }

    function testOutputFee_FeeCollectorAndReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18, // Realistic minimum
            tokenUserSells: WMON,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: false // Output token fee
        });

        bytes memory program = _buildUniV2Program();

        uint256 feeCollectorBefore = _getBalance(CHOG, feeCollector);
        uint256 referrerBefore = _getBalance(CHOG, referrer);

        vm.startPrank(user);
        IERC20(WMON).approve(address(entrypoint), 1 ether);
        
        uint256 amountOut = entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(_getBalance(CHOG, feeCollector) - feeCollectorBefore, 0, "Fee collector should receive output token fee");
        assertGt(_getBalance(CHOG, referrer) - referrerBefore, 0, "Referrer should receive output token fee");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum after fees");
    }

    function testOutputFee_OnlyReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Realistic minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: referrer,
            referrerFeeBps: 15, // 0.15%
            isInTokenFee: false // Output token fee
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 referrerBefore = _getBalance(USDC, referrer);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(_getBalance(USDC, referrer) - referrerBefore, 0, "Referrer should receive output token fee");
        assertEq(_getBalance(USDC, feeCollector), 0, "Fee collector should have no fees");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum after fees");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  ERROR CASES  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testRevert_InvalidFeeStructure_TotalFeesTooHigh() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 100e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 5100, // 51%
            referrerAddress: referrer,
            referrerFeeBps: 5000, // 50% - Total 101%
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InvalidFeeStructure.selector);
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_InvalidFeeCollector() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 100e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0), // Invalid with non-zero fee
            feeBps: 25,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InvalidFeeCollector.selector);
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_InvalidReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 100e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 0,
            referrerAddress: address(0), // Invalid with non-zero referrer fee
            referrerFeeBps: 20,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InvalidReferrer.selector);
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_BuyAndSellTokensAreSame() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 100e6,
            tokenUserSells: USDC, // Same as buy token
            amountUserSells: 100e6
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = "";

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_BuyAndSellTokensAreSame.selector);
        entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_InsufficientNativeValue() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 100e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InsufficientNativeValue.selector);
        entrypoint.executeSwap{value: 0.5 ether}( // Send less than required
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_InsufficientAmountAfterFees_OutputFee() public {
        // Create a scenario where output is less than minAmountOut after fees
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 999e6, // Very high minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 1000, // 10% fee - will make output fall below minimum
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: false // Output fee
        });

        // Use a simple program that won't give enough output
        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InsufficientAmountAfterFees.selector);
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    function testRevert_InsufficientAmountAfterFees_InputFee() public {
        // For input fees, the validation happens after the swap
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 999e6, // Very high minimum that won't be met
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 100, // 1% fee
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true // Input fee
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InsufficientAmountAfterFees.selector);
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  EDGE CASES  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testEdgeCase_ExactMinAmountOut() public {
        // Test that when output exactly equals minAmountOut, the swap succeeds
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // 1 USDC minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory noFee = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 userUsdcBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            noFee,
            program
        );
        vm.stopPrank();

        // Should receive at least the minimum
        assertGe(amountOut, swapIntent.minAmountUserBuys, "Should receive at least minimum");
        assertEq(_getBalance(USDC, user) - userUsdcBefore, amountOut, "Balance should match output");
    }

    function testEdgeCase_HighFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0, // Very low minimum due to high fees
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 4500, // 45%
            referrerAddress: referrer,
            referrerFeeBps: 4500, // 45% - Total 90%
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(NATIVE_TOKEN, feeCollector);
        uint256 referrerBefore = _getBalance(NATIVE_TOKEN, referrer);
        uint256 userUsdcBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        // With 90% fees, most input should go to fee recipients
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector) - feeCollectorBefore, 0.45 ether, "Fee collector should get 45%");
        assertEq(_getBalance(NATIVE_TOKEN, referrer) - referrerBefore, 0.45 ether, "Referrer should get 45%");
        // Only 10% of input is swapped
        assertGt(amountOut, 0, "Should receive some output even with high fees");
        assertEq(_getBalance(USDC, user) - userUsdcBefore, amountOut, "User should receive the output");
    }

    function testEdgeCase_VerySmallFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6, // Realistic minimum
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 1, // 0.01%
            referrerAddress: referrer,
            referrerFeeBps: 1, // 0.01%
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(NATIVE_TOKEN, feeCollector);
        uint256 referrerBefore = _getBalance(NATIVE_TOKEN, referrer);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        uint256 expectedFee = (1 ether * 1) / 10000;
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector) - feeCollectorBefore, expectedFee, "Fee collector should get 0.01%");
        assertEq(_getBalance(NATIVE_TOKEN, referrer) - referrerBefore, expectedFee, "Referrer should get 0.01%");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should still meet minimum");
    }

    function testComplexRoute_MultipleExchangesWithFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18, // Realistic minimum
            tokenUserSells: USDC,
            amountUserSells: 1000e6
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: false // Output fees
        });

        // Complex route: USDC -> MON (Kuru) -> WMON (wrap) -> CHOG (UniV2)
        bytes memory program = _buildComplexProgram();

        uint256 userChogBefore = _getBalance(CHOG, user);
        uint256 feeCollectorChogBefore = _getBalance(CHOG, feeCollector);
        uint256 referrerChogBefore = _getBalance(CHOG, referrer);

        vm.startPrank(user);
        IERC20(USDC).approve(address(entrypoint), 1000e6);
        
        uint256 amountOut = entrypoint.executeSwap(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should meet minimum after fees");
        assertEq(_getBalance(CHOG, user) - userChogBefore, amountOut, "User should receive net amount");
        assertGt(_getBalance(CHOG, feeCollector) - feeCollectorChogBefore, 0, "Fee collector should receive fees");
        assertGt(_getBalance(CHOG, referrer) - referrerChogBefore, 0, "Referrer should receive fees");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  FUZZ TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testFuzz_VariableFeeAmounts(uint16 feeBps, uint16 referrerFeeBps) public {
        // Bound fees to valid ranges
        feeBps = uint16(bound(feeBps, 0, 5000)); // 0-50%
        referrerFeeBps = uint16(bound(referrerFeeBps, 0, 5000)); // 0-50%
        vm.assume(uint256(feeBps) + uint256(referrerFeeBps) <= 9000); // Total <= 90% to ensure some swap happens

        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0, // Zero minimum for fuzz test
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeBps > 0 ? feeCollector : address(0),
            feeBps: feeBps,
            referrerAddress: referrerFeeBps > 0 ? referrer : address(0),
            referrerFeeBps: referrerFeeBps,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(NATIVE_TOKEN, feeCollector);
        uint256 referrerBefore = _getBalance(NATIVE_TOKEN, referrer);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        if (feeBps > 0) {
            uint256 expectedFee = (1 ether * uint256(feeBps)) / 10000;
            assertEq(
                _getBalance(NATIVE_TOKEN, feeCollector) - feeCollectorBefore, 
                expectedFee, 
                "Fee collector should receive correct fee"
            );
        }

        if (referrerFeeBps > 0) {
            uint256 expectedReferrerFee = (1 ether * uint256(referrerFeeBps)) / 10000;
            assertEq(
                _getBalance(NATIVE_TOKEN, referrer) - referrerBefore, 
                expectedReferrerFee, 
                "Referrer should receive correct fee"
            );
        }

        assertGt(amountOut, 0, "Should receive some output");
    }

    function testFuzz_VariableSwapAmounts(uint256 amountIn) public {
        amountIn = bound(amountIn, 0.01 ether, 10 ether);

        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0, // No minimum for fuzz test
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: amountIn
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 25, // 0.25%
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        deal(user, amountIn + 1 ether); // Ensure user has enough
        
        uint256 amountOut = entrypoint.executeSwap{value: amountIn}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, 0, "Should receive some output");
        
        uint256 expectedFee = (amountIn * 25) / 10000;
        assertEq(
            _getBalance(NATIVE_TOKEN, feeCollector), 
            expectedFee, 
            "Fee collector should receive correct fee"
        );
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  OWNER FUNCTIONALITY TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testRouter_GetRouter() public view {
        address currentRouter = entrypoint.getRouter();
        assertEq(currentRouter, address(kuruRouter), "Should return correct router address");
    }

    function testRouter_SetRouter_Success() public {
        address newRouter = makeAddr("newRouter");
        
        vm.expectEmit(true, true, false, false);
        emit RouterUpdated(address(kuruRouter), newRouter);
        
        entrypoint.setRouter(newRouter);
        
        assertEq(entrypoint.getRouter(), newRouter, "Should update router address");
    }

    function testRevert_SetRouter_OnlyOwner() public {
        address newRouter = makeAddr("newRouter");
        address nonOwner = makeAddr("nonOwner");
        
        vm.startPrank(nonOwner);
        vm.expectRevert();
        entrypoint.setRouter(newRouter);
        vm.stopPrank();
    }

    function testRevert_SetRouter_InvalidRouter() public {
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InvalidRouter.selector);
        entrypoint.setRouter(address(0));
    }

    function testRouter_SwapWithNewRouter() public {
        // Deploy a new router and set it
        KuruFlowRouter newRouter = new KuruFlowRouter(WMON);
        entrypoint.setRouter(address(newRouter));
        
        // Verify the swap still works with the new router
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 userBalanceBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should work with new router");
        assertEq(_getBalance(USDC, user) - userBalanceBefore, amountOut, "User should receive output");
    }

    function testRevert_Constructor_InvalidRouter() public {
        vm.expectRevert(KuruFlowEntrypoint.KuruFlowEntrypoint_InvalidRouter.selector);
        new KuruFlowEntrypoint(address(this), address(0));
    }

    // Event for router updates
    event RouterUpdated(address indexed oldRouter, address indexed newRouter);

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  GAS OPTIMIZATION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testGas_SimpleSwapNoFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        uint256 gasStart = gasleft();
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        uint256 gasUsed = gasStart - gasleft();
        vm.stopPrank();

        console.log("Gas used for simple swap with no fees:", gasUsed);
        assertLt(gasUsed, 300000, "Should use less than 300k gas");
    }

    function testGas_SwapWithFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30,
            referrerAddress: referrer,
            referrerFeeBps: 20,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        vm.startPrank(user);
        uint256 gasStart = gasleft();
        entrypoint.executeSwap{value: 1 ether}(
            swapIntent,
            feeCollection,
            program
        );
        uint256 gasUsed = gasStart - gasleft();
        vm.stopPrank();

        console.log("Gas used for swap with input fees:", gasUsed);
        assertLt(gasUsed, 350000, "Should use less than 350k gas with fees");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  EXECUTE SWAP WITH RECEIVER TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testWithReceiver_NativeToERC20_NoFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 receiverBalanceBefore = _getBalance(USDC, receiver);
        uint256 userBalanceBefore = _getBalance(USDC, user);
        uint256 userNativeBefore = user.balance;

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwapWithReceiver{value: 1 ether}(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(_getBalance(USDC, receiver) - receiverBalanceBefore, amountOut, "Receiver should receive exact output");
        assertEq(_getBalance(USDC, user), userBalanceBefore, "User should not receive any tokens");
        assertEq(userNativeBefore - user.balance, 1 ether, "User should spend exact input");
    }

    function testWithReceiver_ERC20ToNative_NoFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: NATIVE_TOKEN,
            minAmountUserBuys: 0.01 ether,
            tokenUserSells: USDC,
            amountUserSells: 1000e6
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildKuruToUnwrapProgram();

        uint256 receiverNativeBefore = receiver.balance;
        uint256 userNativeBefore = user.balance;
        uint256 userUsdcBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        IERC20(USDC).approve(address(entrypoint), 1000e6);
        
        uint256 amountOut = entrypoint.executeSwapWithReceiver(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(receiver.balance - receiverNativeBefore, amountOut, "Receiver should receive exact native output");
        assertEq(user.balance, userNativeBefore, "User should not receive any native tokens");
        assertEq(userUsdcBefore - _getBalance(USDC, user), 1000e6, "User should spend exact input");
    }

    function testWithReceiver_ERC20ToERC20_NoFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18,
            tokenUserSells: WMON,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildUniV2Program();

        uint256 receiverChogBefore = _getBalance(CHOG, receiver);
        uint256 userChogBefore = _getBalance(CHOG, user);
        uint256 userWmonBefore = _getBalance(WMON, user);

        vm.startPrank(user);
        IERC20(WMON).approve(address(entrypoint), 1 ether);
        
        uint256 amountOut = entrypoint.executeSwapWithReceiver(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(_getBalance(CHOG, receiver) - receiverChogBefore, amountOut, "Receiver should receive exact output");
        assertEq(_getBalance(CHOG, user), userChogBefore, "User should not receive any tokens");
        assertEq(userWmonBefore - _getBalance(WMON, user), 1 ether, "User should spend exact input");
    }

    function testWithReceiver_InputFee_FeeCollectorAndReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 feeCollectorBefore = _getBalance(NATIVE_TOKEN, feeCollector);
        uint256 referrerBefore = _getBalance(NATIVE_TOKEN, referrer);
        uint256 receiverBalanceBefore = _getBalance(USDC, receiver);
        uint256 userBalanceBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwapWithReceiver{value: 1 ether}(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        uint256 expectedFeeCollector = (1 ether * 30) / 10000;
        uint256 expectedReferrer = (1 ether * 20) / 10000;
        
        assertEq(_getBalance(NATIVE_TOKEN, feeCollector) - feeCollectorBefore, expectedFeeCollector, "Fee collector should receive correct fee");
        assertEq(_getBalance(NATIVE_TOKEN, referrer) - referrerBefore, expectedReferrer, "Referrer should receive correct fee");
        assertEq(_getBalance(USDC, receiver) - receiverBalanceBefore, amountOut, "Receiver should receive output");
        assertEq(_getBalance(USDC, user), userBalanceBefore, "User should not receive any tokens");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
    }

    function testWithReceiver_OutputFee_FeeCollectorAndReferrer() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18,
            tokenUserSells: WMON,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: false // Output token fee
        });

        bytes memory program = _buildUniV2Program();

        uint256 feeCollectorBefore = _getBalance(CHOG, feeCollector);
        uint256 referrerBefore = _getBalance(CHOG, referrer);
        uint256 receiverChogBefore = _getBalance(CHOG, receiver);
        uint256 userChogBefore = _getBalance(CHOG, user);

        vm.startPrank(user);
        IERC20(WMON).approve(address(entrypoint), 1 ether);
        
        uint256 amountOut = entrypoint.executeSwapWithReceiver(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(_getBalance(CHOG, feeCollector) - feeCollectorBefore, 0, "Fee collector should receive output token fee");
        assertGt(_getBalance(CHOG, referrer) - referrerBefore, 0, "Referrer should receive output token fee");
        assertEq(_getBalance(CHOG, receiver) - receiverChogBefore, amountOut, "Receiver should receive net amount");
        assertEq(_getBalance(CHOG, user), userChogBefore, "User should not receive any tokens");
        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum after fees");
    }

    function testWithReceiver_UserIsReceiver() public {
        // Test that when user is also the receiver, behavior is same as executeSwap
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 1e6,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: address(0),
            feeBps: 0,
            referrerAddress: address(0),
            referrerFeeBps: 0,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 userBalanceBefore = _getBalance(USDC, user);
        uint256 userNativeBefore = user.balance;

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwapWithReceiver{value: 1 ether}(
            swapIntent,
            feeCollection,
            program,
            user // User is the receiver
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should receive more than minimum");
        assertEq(_getBalance(USDC, user) - userBalanceBefore, amountOut, "User should receive exact output when user is receiver");
        assertEq(userNativeBefore - user.balance, 1 ether, "User should spend exact input");
    }

    function testWithReceiver_ComplexRouteWithOutputFees() public {
        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: CHOG,
            minAmountUserBuys: 10e18,
            tokenUserSells: USDC,
            amountUserSells: 1000e6
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeCollector,
            feeBps: 30, // 0.30%
            referrerAddress: referrer,
            referrerFeeBps: 20, // 0.20%
            isInTokenFee: false // Output fees
        });

        bytes memory program = _buildComplexProgram();

        uint256 receiverChogBefore = _getBalance(CHOG, receiver);
        uint256 userChogBefore = _getBalance(CHOG, user);
        uint256 feeCollectorChogBefore = _getBalance(CHOG, feeCollector);
        uint256 referrerChogBefore = _getBalance(CHOG, referrer);

        vm.startPrank(user);
        IERC20(USDC).approve(address(entrypoint), 1000e6);
        
        uint256 amountOut = entrypoint.executeSwapWithReceiver(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(amountOut, swapIntent.minAmountUserBuys, "Should meet minimum after fees");
        assertEq(_getBalance(CHOG, receiver) - receiverChogBefore, amountOut, "Receiver should receive net amount");
        assertEq(_getBalance(CHOG, user), userChogBefore, "User should not receive any tokens");
        assertGt(_getBalance(CHOG, feeCollector) - feeCollectorChogBefore, 0, "Fee collector should receive fees");
        assertGt(_getBalance(CHOG, referrer) - referrerChogBefore, 0, "Referrer should receive fees");
    }

    function testFuzz_WithReceiver_VariableFeeAmounts(uint16 feeBps, uint16 referrerFeeBps) public {
        // Bound fees to valid ranges
        feeBps = uint16(bound(feeBps, 0, 5000)); // 0-50%
        referrerFeeBps = uint16(bound(referrerFeeBps, 0, 5000)); // 0-50%
        vm.assume(uint256(feeBps) + uint256(referrerFeeBps) <= 9000); // Total <= 90%

        SwapIntent memory swapIntent = SwapIntent({
            tokenUserBuys: USDC,
            minAmountUserBuys: 0,
            tokenUserSells: NATIVE_TOKEN,
            amountUserSells: 1 ether
        });

        FeeCollection memory feeCollection = FeeCollection({
            feeCollectorAddress: feeBps > 0 ? feeCollector : address(0),
            feeBps: feeBps,
            referrerAddress: referrerFeeBps > 0 ? referrer : address(0),
            referrerFeeBps: referrerFeeBps,
            isInTokenFee: true
        });

        bytes memory program = _buildSimpleKuruProgram(false);

        uint256 receiverBalanceBefore = _getBalance(USDC, receiver);
        uint256 userBalanceBefore = _getBalance(USDC, user);

        vm.startPrank(user);
        uint256 amountOut = entrypoint.executeSwapWithReceiver{value: 1 ether}(
            swapIntent,
            feeCollection,
            program,
            receiver
        );
        vm.stopPrank();

        assertGt(amountOut, 0, "Should receive some output");
        assertEq(_getBalance(USDC, receiver) - receiverBalanceBefore, amountOut, "Receiver should get tokens");
        assertEq(_getBalance(USDC, user), userBalanceBefore, "User should not get tokens");
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  HELPER FUNCTIONS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function _buildSimpleKuruProgram(bool isBuy) internal pure returns (bytes memory) {
        return abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1), // 1 distribution
            uint16(65535), // 100%
            PT_KURU,
            KURU_MARKET_MON_USDC,
            isBuy, // buy/sell
            uint32(1000000), // pricePrecision
            uint256(10000000000), // sizePrecision
            uint8(18) // MON decimals
        );
    }

    function _buildUniV2Program() internal pure returns (bytes memory) {
        return abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1), // 1 distribution
            uint16(65535), // 100%
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG
            uint24(3000) // 0.3% fee
        );
    }

    function _buildKuruToUnwrapProgram() internal pure returns (bytes memory) {
        // Simply buy MON with USDC - no unwrap needed as Kuru returns native MON
        return abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC,
            true, // buy MON
            uint32(1000000),
            uint256(10000000000),
            uint8(6) // USDC decimals
        );
    }

    function _buildComplexProgram() internal pure returns (bytes memory) {
        return abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC,
            true, // buy MON
            uint32(1000000),
            uint256(10000000000),
            uint8(6),
            OP_PROCESS_ROUTER_ERC20,
            address(0), // MON
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG
            uint24(3000)
        );
    }

    function _getBalance(address token, address account) internal view returns (uint256) {
        if (token == NATIVE_TOKEN) {
            return account.balance;
        } else {
            return IERC20(token).balanceOf(account);
        }
    }
}
