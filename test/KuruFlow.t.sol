// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console.sol";
import "../src/flow/KuruFlow.sol";

contract KuruFlowTest is Test {
    KuruFlowRouter public router;

    // ═══════════════════════════════════════════════════════════════════════════════
    // ⚠️  NOTE: ALL ADDRESSES BELOW ARE TESTNET ADDRESSES (Monad Testnet)
    // ⚠️  These are for testing purposes only and have no real value
    // ═══════════════════════════════════════════════════════════════════════════════

    // Testnet token addresses on Monad
    address constant WMON = 0x760AfE86e5de5fa0Ee542fc7B7B713e1c5425701;
    address constant USDC = address(0xf817257fed379853cDe0fa4F97AB987181B1E5Ea);
    address constant USDT = address(0x88b8E2161DEDC77EF4ab7585569D2415a1C1055D);
    address constant SMON = address(0x07AabD925866E8353407E67C1D157836f7Ad923e);
    address constant CHOG = address(0xE0590015A873bF326bd645c3E1266d4db41C4E6B);

    // Testnet exchange addresses
    address constant KURU_MARKET_MON_USDC =
        0xD3AF145f1Aa1A471b5f0F62c52Cf8fcdc9AB55D3; // MON(base)-USDC(quote)
    address constant KURU_MARKET_CHOG_MON =
        0x277bF4a0AAc16f19d7bf592FeFFc8D2d9a890508; // CHOG(base)-MON(quote)

    address constant UNIV2_PAIR_WMON_CHOG =
        0xc0ce32EEe0eb8bF24FA2b00923a78abc5002f91e; // WMON/CHOG

    address constant UNIV3_POOL_WMON_CHOG =
        0x01F4E5aeAe0Dd95048b526a11eB7e20F68802F2e; // WMON-CHOG

    address constant PANCAKEV3_POOL_WMON_CHOG =
        0x3505001F8141cb99fC28E58Cf1843309cFFaC868; // WMON/CHOG

    address constant CRYSTAL_MARKET_MON_USDC =
        0xCd5455B24f3622A1CfEce944615AE5Bc8f36Ee18; // MON(base)-USDC(quote)

    address constant CURVE_POOL_USDC_USDT =
        0x269b47978f4348C96f521658eF452fF85906fcfe; // USDC/USDT Curve stableswap-ng

    address constant CURVE_POOL_WMON_USDT =
        0x8e3da27b6496Ca4373Ad8261835f56d0107c8E25; // WMON/USDT Curve two crypto

    address constant CURVE_POOL_TRICRYPTO_SMON_USDT_WMON =
        0x5Cb1aEa23DBF233E1D8868a6F067FdEFF8bc6F5D; // sMON/USDT/WMON Curve tricrypto

    address constant TRADERJOE_PAIR_WMON_USDC = 0x0b14B90D44Bb3625F97CAaB714EBccA45005b7D0; // WMON/USDC TraderJoe pair

    address constant PALINDROME_FI_POOL_WMON_USDC = 0x89B1d3cd476b03f803BD58f1b47A34b7e8A3Dc35;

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

        // Deploy router
        router = new KuruFlowRouter(WMON);

        // Setup initial balances for testing
        _setupBalances();

        // Get real token addresses from the markets
        _discoverTokenAddresses();
    }

    function _discoverTokenAddresses() internal pure {
        // We'll use the markets to discover the actual token addresses
        // This is a placeholder - in real implementation you'd query the markets
        console.log("WMON address:", WMON);
        console.log("Kuru MON-USDC market:", KURU_MARKET_MON_USDC);
        console.log("Kuru CHOG-MON market:", KURU_MARKET_CHOG_MON);
        console.log("UniV2 WMON/CHOG pair:", UNIV2_PAIR_WMON_CHOG);
        console.log("UniV3 WMON-CHOG pool:", UNIV3_POOL_WMON_CHOG);
        console.log("PancakeV3 WMON/CHOG pool:", PANCAKEV3_POOL_WMON_CHOG);
        console.log("Crystal MON-USDC market:", CRYSTAL_MARKET_MON_USDC);
        console.log("Curve USDC/USDT pool:", CURVE_POOL_USDC_USDT);
        console.log("Curve WMON/USDT pool:", CURVE_POOL_WMON_USDT);
        console.log("Curve tricrypto sMON/USDT/WMON pool:", CURVE_POOL_TRICRYPTO_SMON_USDT_WMON);
        console.log("TraderJoe WMON/USDC pair:", TRADERJOE_PAIR_WMON_USDC);
    }

    function _setupBalances() internal {
        // Give users some native MON
        vm.deal(user1, 100 ether);
        vm.deal(user2, 100 ether);

        // Mock ERC20 balances - use deal() for testing
        deal(WMON, user1, 50 ether);
        deal(WMON, user2, 25 ether);

        // Will need to update these when we have real USDC/CHOG addresses
        if (USDC != address(0x2)) {
            deal(USDC, user1, 10000e6); // 10k USDC
            deal(USDC, user2, 5000e6);
        }

        if (USDT != address(0x1234567890123456789012345678901234567890)) {
            deal(USDT, user1, 10000e6); // 10k USDT (6 decimals)
            deal(USDT, user2, 5000e6);
        }

        if (SMON != address(0x0)) {
            deal(SMON, user1, 10000e18); // 10k sMON (18 decimals)
            deal(SMON, user2, 5000e18);
        }

        if (CHOG != address(0x3)) {
            deal(CHOG, user1, 1000000e18); // 1M CHOG
            deal(CHOG, user2, 500000e18);
        }
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  SINGLE EXCHANGE TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testWrapMONToWMON() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_WRAP, // Wrap pool type
            uint8(1) // flags: wrap=true
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0), // tokenIn (native MON)
            1 ether, // amountIn
            WMON, // tokenOut (WMON)
            0, // minAmountOut
            program
        );

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertEq(
            wmonBalanceAfter - wmonBalanceBefore,
            1 ether,
            "Should wrap 1 MON to WMON"
        );

        vm.stopPrank();
    }

    function testUnwrapWMONToMON() public {
        vm.startPrank(user1);

        // Approve router to spend WMON
        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON, // Process WMON from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_WRAP, // Wrap pool type
            uint8(0) // flags: wrap=false (unwrap)
        );

        uint256 monBalanceBefore = user1.balance;

        router.executeRoute(
            WMON, // tokenIn
            1 ether, // amountIn
            address(0), // tokenOut (native MON)
            0, // minAmountOut
            program
        );

        uint256 monBalanceAfter = user1.balance;
        assertEq(
            monBalanceAfter - monBalanceBefore,
            1 ether,
            "Should unwrap 1 WMON to MON"
        );

        vm.stopPrank();
    }

    function testUniV2WMONToCHOGSwap() public {
        vm.startPrank(user1);

        // Approve router to spend WMON
        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON, // Process WMON from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_UNIV2, // UniV2 pool type
            UNIV2_PAIR_WMON_CHOG, // Pool address
            uint8(0), // Direction (0 = token0->token1, 1 = token1->token0)
            uint24(3000) // Fee (0.3%)
        );

        uint256 chogBalanceBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute(
            WMON, // tokenIn
            1 ether, // amountIn
            CHOG, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 chogBalanceAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogBalanceAfter,
            chogBalanceBefore,
            "Should receive CHOG from UniV2 swap"
        );

        vm.stopPrank();
    }

    function testUniV2CHOGToWMONSwap() public {
        vm.startPrank(user1);

        // Approve router to spend CHOG
        IERC20(CHOG).approve(address(router), 1000 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG, // Process CHOG from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_UNIV2, // UniV2 pool type
            UNIV2_PAIR_WMON_CHOG, // Pool address
            uint8(1), // Direction (1 = token1->token0)
            uint24(3000) // Fee (0.3%)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(
            CHOG, // tokenIn
            1000 ether, // amountIn
            WMON, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from UniV2 swap"
        );

        vm.stopPrank();
    }

    function testUniV3WMONToCHOGSwap() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(1) // zeroForOne directio
        );

        uint256 chogBalanceBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute(WMON, 1 ether, CHOG, 0, program);

        uint256 chogBalanceAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogBalanceAfter,
            chogBalanceBefore,
            "Should receive CHOG from UniV3 swap"
        );

        vm.stopPrank();
    }

    function testUniV3CHOGToWMONSwap() public {
        vm.startPrank(user1);

        IERC20(CHOG).approve(address(router), 1000 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(0) // zeroForOne direction (opposite)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(CHOG, 1000 ether, WMON, 0, program);

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from UniV3 swap"
        );

        vm.stopPrank();
    }

    function testPancakeV3WMONToCHOGSwap() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV3, // PancakeV3 uses same interface as UniV3
            PANCAKEV3_POOL_WMON_CHOG,
            uint8(1) // zeroForOne direction
        );

        uint256 chogBalanceBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute(WMON, 1 ether, CHOG, 0, program);

        uint256 chogBalanceAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogBalanceAfter,
            chogBalanceBefore,
            "Should receive CHOG from PancakeV3 swap"
        );

        vm.stopPrank();
    }

    function testKuruBuyMONWithUSDC() public {
        vm.startPrank(user1);

        IERC20(USDC).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC, // market address
            true, // isBuy (buying MON with USDC)
            uint32(1000000), // pricePrecision
            uint256(10000000000), // sizePrecision
            uint8(6) // tokenDecimals (USDC has 6 decimals)
        );

        uint256 monBalanceBefore = user1.balance;

        router.executeRoute(USDC, 1000e6, address(0), 0, program);

        uint256 monBalanceAfter = user1.balance;
        assertGt(
            monBalanceAfter,
            monBalanceBefore,
            "Should receive MON from Kuru market"
        );

        vm.stopPrank();
    }

    function testKuruSellMONForUSDC() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC, // market address
            false, // isSell (selling MON for USDC)
            uint32(1000000), // pricePrecision
            uint256(10000000000), // sizePrecision
            uint8(18) // tokenDecimals (MON has 18 decimals)
        );

        uint256 usdcBalanceBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            USDC,
            0,
            program
        );

        uint256 usdcBalanceAfter = IERC20(USDC).balanceOf(user1);
        assertGt(
            usdcBalanceAfter,
            usdcBalanceBefore,
            "Should receive USDC from Kuru market"
        );

        vm.stopPrank();
    }

    function testKuruBuyCHOGWithMON() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_CHOG_MON, // market address (CHOG(base)-MON(quote))
            true, // isBuy (buying CHOG with MON)
            uint32(1000000000), // pricePrecision
            uint256(10000000), // sizePrecision
            uint8(18) // tokenDecimals (MON has 18 decimals)
        );

        uint256 chogBalanceBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );

        uint256 chogBalanceAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogBalanceAfter,
            chogBalanceBefore,
            "Should receive CHOG from Kuru market"
        );

        vm.stopPrank();
    }

    function testKuruSellCHOGForMON() public {
        vm.startPrank(user1);

        IERC20(CHOG).approve(address(router), 1000 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_CHOG_MON, // market address (CHOG(base)-MON(quote))
            false, // isSell (selling CHOG for MON)
            uint32(1000000000), // pricePrecision (using 1e6 instead of 1e18 for uint32)
            uint256(10000000), // sizePrecision
            uint8(18) // tokenDecimals (CHOG has 18 decimals)
        );

        uint256 monBalanceBefore = user1.balance;

        router.executeRoute(CHOG, 1000 ether, address(0), 0, program);

        uint256 monBalanceAfter = user1.balance;
        assertGt(
            monBalanceAfter,
            monBalanceBefore,
            "Should receive MON from Kuru market"
        );

        vm.stopPrank();
    }

    function testCrystalBuyMONWithUSDC() public {
        vm.startPrank(user1);

        IERC20(USDC).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_CRYSTAL,
            CRYSTAL_MARKET_MON_USDC, // market address
            true, // isBuy
            uint256(1), // orderType
            OP_PROCESS_ROUTER_ERC20,
            WMON, // Process WMON of router
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_WRAP, // Wrap pool type
            uint8(0) // flags: wrap=false (unwrap)
        );

        uint256 monBalanceBefore = user1.balance;

        router.executeRoute(USDC, 1000e6, address(0), 0, program);

        uint256 monBalanceAfter = user1.balance;
        assertGt(
            monBalanceAfter,
            monBalanceBefore,
            "Should receive MON from Crystal market"
        );

        vm.stopPrank();
    }

    function testCrystalSellMONForUSDC() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_WRAP, // Wrap pool type
            uint8(1), // flags: wrap=true
            OP_PROCESS_ROUTER_ERC20,
            WMON, // Process WMON of router
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_CRYSTAL, // Crystal pool type
            CRYSTAL_MARKET_MON_USDC, // market address
            false, // isBuy == false (selling MON for USDC)
            uint256(1) // orderType
        );

        uint256 usdcBalanceBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            USDC,
            0,
            program
        );

        uint256 usdcBalanceAfter = IERC20(USDC).balanceOf(user1);
        assertGt(
            usdcBalanceAfter,
            usdcBalanceBefore,
            "Should receive USDC from Crystal market"
        );

        vm.stopPrank();
    }

    function testCurveUSDTToUSDCSwap() public {
        vm.startPrank(user1);

        IERC20(USDT).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDT,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_USDC_USDT,
            uint8(0), // poolType (0 = stableswap)
            uint8(0), // fromIndex (USDT = index 0)
            uint8(1)  // toIndex (USDC = index 1)
        );

        uint256 usdcBalanceBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute(USDT, 1000e6, USDC, 0, program);

        uint256 usdcBalanceAfter = IERC20(USDC).balanceOf(user1);
        assertGt(
            usdcBalanceAfter,
            usdcBalanceBefore,
            "Should receive USDC from Curve USDT->USDC swap"
        );

        vm.stopPrank();
    }

    function testCurveUSDCToUSDTSwap() public {
        vm.startPrank(user1);

        IERC20(USDC).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_USDC_USDT,
            uint8(0), // poolType (0 = stableswap)
            uint8(1), // fromIndex (USDC = index 1)
            uint8(0)  // toIndex (USDT = index 0)
        );

        uint256 usdtBalanceBefore = IERC20(USDT).balanceOf(user1);

        router.executeRoute(USDC, 1000e6, USDT, 0, program);

        uint256 usdtBalanceAfter = IERC20(USDT).balanceOf(user1);
        assertGt(
            usdtBalanceAfter,
            usdtBalanceBefore,
            "Should receive USDT from Curve USDC->USDT swap"
        );

        vm.stopPrank();
    }

    function testCurveInvalidSwapShouldRevert() public {
        vm.startPrank(user1);

        IERC20(USDC).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_USDC_USDT,
            uint8(0), // poolType (0 = stableswap)
            uint8(2), // fromIndex (invalid index 2)
            uint8(0)  // toIndex (USDT = index 0)
        );

        // Should revert when trying to swap from invalid token index 2
        vm.expectRevert();
        router.executeRoute(USDC, 1000e6, USDT, 0, program);

        vm.stopPrank();
    }

    function testCurveWMONToUSDTSwap() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_WMON_USDT,
            uint8(1), // poolType (1 = crypto)
            uint8(0), // fromIndex (WMON = index 0)
            uint8(1)  // toIndex (USDT = index 1)
        );

        uint256 usdtBalanceBefore = IERC20(USDT).balanceOf(user1);

        router.executeRoute(WMON, 1 ether, USDT, 0, program);

        uint256 usdtBalanceAfter = IERC20(USDT).balanceOf(user1);
        assertGt(
            usdtBalanceAfter,
            usdtBalanceBefore,
            "Should receive USDT from Curve WMON->USDT swap"
        );

        vm.stopPrank();
    }

    function testCurveUSDTToWMONSwap() public {
        vm.startPrank(user1);

        IERC20(USDT).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDT,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_WMON_USDT,
            uint8(1), // poolType (1 = crypto)
            uint8(1), // fromIndex (USDT = index 1)
            uint8(0)  // toIndex (WMON = index 0)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(USDT, 1000e6, WMON, 0, program);

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from Curve USDT->WMON swap"
        );

        vm.stopPrank();
    }

    function testCurveWMONUSDTInvalidSwapShouldRevert() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_WMON_USDT,
            uint8(1), // poolType (1 = crypto)
            uint8(2), // fromIndex (invalid index 2)
            uint8(0)  // toIndex (WMON = index 0)
        );

        // Should revert when trying to swap from invalid token index 2
        vm.expectRevert();
        router.executeRoute(WMON, 1 ether, WMON, 0, program);

        vm.stopPrank();
    }

    function testCurveTricryptoSMONToUSDTSwap() public {
        vm.startPrank(user1);

        IERC20(SMON).approve(address(router), 1000e18);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            SMON,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_TRICRYPTO_SMON_USDT_WMON,
            uint8(1), // poolType (1 = crypto/tricrypto)
            uint8(0), // fromIndex (sMON = index 0)
            uint8(1)  // toIndex (USDT = index 1)
        );

        uint256 usdtBalanceBefore = IERC20(USDT).balanceOf(user1);

        router.executeRoute(SMON, 1e18, USDT, 0, program);

        uint256 usdtBalanceAfter = IERC20(USDT).balanceOf(user1);
        assertGt(
            usdtBalanceAfter,
            usdtBalanceBefore,
            "Should receive USDT from Curve tricrypto sMON->USDT swap"
        );

        vm.stopPrank();
    }

    function testCurveTricryptoUSDTToWMONSwap() public {
        vm.startPrank(user1);

        IERC20(USDT).approve(address(router), 1000e6);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDT,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_TRICRYPTO_SMON_USDT_WMON,
            uint8(1), // poolType (1 = crypto/tricrypto)
            uint8(1), // fromIndex (USDT = index 1)
            uint8(2)  // toIndex (WMON = index 2)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(USDT, 1e6, WMON, 0, program);

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from Curve tricrypto USDT->WMON swap"
        );

        vm.stopPrank();
    }

    function testCurveTricryptoWMONToSMONSwap() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_TRICRYPTO_SMON_USDT_WMON,
            uint8(1), // poolType (1 = crypto/tricrypto)
            uint8(2), // fromIndex (WMON = index 2)
            uint8(0)  // toIndex (sMON = index 0)
        );

        uint256 smonBalanceBefore = IERC20(SMON).balanceOf(user1);

        router.executeRoute(WMON, 1 ether, SMON, 0, program);

        uint256 smonBalanceAfter = IERC20(SMON).balanceOf(user1);
        assertGt(
            smonBalanceAfter,
            smonBalanceBefore,
            "Should receive sMON from Curve tricrypto WMON->sMON swap"
        );

        vm.stopPrank();
    }

    function testCurveTricryptoInvalidSwapShouldRevert() public {
        vm.startPrank(user1);

        IERC20(SMON).approve(address(router), 1000e18);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            SMON,
            uint8(1),
            uint16(65535),
            PT_CURVE,
            CURVE_POOL_TRICRYPTO_SMON_USDT_WMON,
            uint8(1), // poolType (1 = crypto/tricrypto)
            uint8(0), // fromIndex (sMON = index 0)
            uint8(3)  // toIndex (invalid index 3)
        );

        // Should revert when trying to swap to invalid token index 3
        vm.expectRevert();
        router.executeRoute(SMON, 1000e18, SMON, 0, program);

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  MULTI-HOP COMBINATION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testWrapToUniV2Combo() public {
        vm.startPrank(user1);

        // MON -> WMON (wrap) -> CHOG (UniV2)
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG direction
            uint24(3000)
        );

        uint256 chogBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );

        uint256 chogAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogAfter,
            chogBefore,
            "Should receive CHOG from wrap->UniV2 combo"
        );

        vm.stopPrank();
    }

    function testUniV2ToUniV3Combo() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        // WMON -> CHOG (UniV2) -> WMON (UniV3) - roundtrip test
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1), // 1 distribution
            uint16(65535), // 100% to UniV2
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG
            uint24(3000), // fee
            OP_PROCESS_ROUTER_ERC20,
            CHOG, // Process CHOG balance from router
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(0) // CHOG -> WMON
        );

        uint256 wmonBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(WMON, 1 ether, WMON, 0, program);

        uint256 wmonAfter = IERC20(WMON).balanceOf(user1);
        // Note: Due to slippage and fees, we might get less WMON back
        console.log("WMON before:", wmonBefore);
        console.log("WMON after:", wmonAfter);

        vm.stopPrank();
    }

    function testKuruToCrystalCombo() public {
        vm.startPrank(user1);

        IERC20(USDC).approve(address(router), 1000e6);

        // USDC -> MON (Kuru) -> USDC (Crystal) - roundtrip test
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC,
            true, // buy MON with USDC
            uint32(1000000), // pricePrecision (correct value from previous tests)
            uint256(10000000000), // sizePrecision (correct value from previous tests)
            uint8(6), // USDC decimals
            OP_PROCESS_ROUTER_ERC20,
            address(0), // MON
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap MON to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CRYSTAL,
            CRYSTAL_MARKET_MON_USDC, // This is actually WMON-USDC market
            false, // sell WMON for USDC
            uint256(1) // orderType
        );

        uint256 usdcBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute(USDC, 1000e6, USDC, 0, program);

        uint256 usdcAfter = IERC20(USDC).balanceOf(user1);
        console.log("USDC before:", usdcBefore);
        console.log("USDC after:", usdcAfter);

        vm.stopPrank();
    }

    function testTripleExchangeCombo() public {
        vm.startPrank(user1);

        // MON -> CHOG (Kuru) -> WMON (UniV3) -> MON (unwrap)
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_CHOG_MON,
            true, // buy CHOG with MON
            uint32(1000000000), // pricePrecision (correct value from previous tests)
            uint256(10000000), // sizePrecision (correct value from previous tests)
            uint8(18), // MON decimals
            OP_PROCESS_ROUTER_ERC20,
            CHOG,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(0), // CHOG -> WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(0) // unwrap
        );

        uint256 balanceBefore = user1.balance;

        router.executeRoute{value: 2 ether}(
            address(0),
            2 ether,
            address(0),
            0,
            program
        );

        uint256 balanceAfter = user1.balance;
        console.log("MON before:", balanceBefore);
        console.log("MON after:", balanceAfter);

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  DISTRIBUTION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testMultipleDistributionWMON() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 2 ether);

        // Split 2 WMON: 50% to UniV2, 50% to UniV3 (both WMON->CHOG)
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(2), // 2 distributions
            uint16(32767), // 50% to UniV2
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG
            uint24(3000),
            uint16(32768), // 50% to UniV3
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(1) // WMON -> CHOG
        );

        uint256 chogBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute(WMON, 2 ether, CHOG, 0, program);

        uint256 chogAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogAfter,
            chogBefore,
            "Should receive CHOG from distributed swaps"
        );

        vm.stopPrank();
    }

    function testTripleDistributionMON() public {
        vm.startPrank(user1);

        // Split MON between different MON-CHOG markets to get CHOG, then convert back to MON,
        // then split MON between Kuru and Crystal to get USDC
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(2), // 2 distributions for first split
            uint16(32767), // 50% to Kuru CHOG-MON market (MON->CHOG)
            PT_KURU,
            KURU_MARKET_CHOG_MON,
            true, // buy CHOG with MON
            uint32(1000000000), // pricePrecision
            uint256(10000000), // sizePrecision
            uint8(18), // MON decimals
            uint16(32768), // 50% to UniV2 via wrap (MON->WMON->CHOG)
            PT_WRAP,
            uint8(1), // wrap MON to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON, // Process router's WMON balance
            uint8(1),
            uint16(65535), // 100% of WMON
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // WMON -> CHOG
            uint24(3000),
            // Now convert all CHOG back to MON via UniV3
            OP_PROCESS_ROUTER_ERC20,
            CHOG, // Process all CHOG from router
            uint8(1),
            uint16(65535), // 100% of CHOG
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(0), // CHOG -> WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON, // Process WMON from router
            uint8(1),
            uint16(65535), // 100% of WMON
            PT_WRAP,
            uint8(0), // unwrap WMON to MON
            // Now split the MON between Kuru and Crystal for USDC
            OP_PROCESS_ROUTER_ERC20,
            address(0), // Process MON from router
            uint8(2), // 2 distributions for final split
            uint16(32767), // 50% to Kuru MON-USDC
            PT_KURU,
            KURU_MARKET_MON_USDC,
            false, // sell MON for USDC
            uint32(1000000), // pricePrecision
            uint256(10000000000), // sizePrecision
            uint8(18), // MON decimals
            uint16(32768), // 50% to Crystal WMON-USDC (wrap first)
            PT_WRAP,
            uint8(1), // wrap MON to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON, // Process WMON from router
            uint8(1),
            uint16(65535), // 100% of WMON
            PT_CRYSTAL,
            CRYSTAL_MARKET_MON_USDC, // WMON-USDC market
            false, // sell WMON for USDC
            uint256(1) // orderType
        );

        uint256 usdcBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute{value: 3 ether}(
            address(0),
            3 ether,
            USDC, // Final output is only USDC
            0,
            program
        );

        uint256 usdcAfter = IERC20(USDC).balanceOf(user1);

        assertGt(
            usdcAfter,
            usdcBefore,
            "Should receive USDC from complex distributed swaps"
        );

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  ERROR CONDITION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testSlippageProtection() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        // Set unreasonably high minAmountOut to trigger slippage protection
        vm.expectRevert("SlippageExceeded()");
        router.executeRoute(WMON, 1 ether, CHOG, 1000000 ether, program);

        vm.stopPrank();
    }

    function testInsufficientBalance() public {
        vm.startPrank(user2);

        IERC20(WMON).approve(address(router), 1000 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        // Try to swap more WMON than user2 has
        vm.expectRevert();
        router.executeRoute(WMON, 1000 ether, CHOG, 0, program);

        vm.stopPrank();
    }

    function testInvalidOpcode() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            uint8(0xFF) // Invalid opcode
        );

        vm.expectRevert("InvalidOpCode()");
        router.executeRoute(WMON, 1 ether, CHOG, 0, program);

        vm.stopPrank();
    }

    function testTokenMismatch() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        // Declare CHOG but we have WMON approved
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG, // Wrong token declared
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        vm.expectRevert("TokenMismatch()");
        router.executeRoute(WMON, 1 ether, CHOG, 0, program);

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  GAS OPTIMIZATION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testGasUsageWrapUnwrap() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1) // wrap
        );

        uint256 gasStart = gasleft();
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            WMON,
            0,
            program
        );
        uint256 gasUsed = gasStart - gasleft();

        console.log("Gas used for wrap:", gasUsed);
        assertLt(gasUsed, 100000, "Wrap should use less than 100k gas");

        vm.stopPrank();
    }

    function testGasUsageSingleSwap() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        uint256 gasStart = gasleft();
        router.executeRoute(WMON, 1 ether, CHOG, 0, program);
        uint256 gasUsed = gasStart - gasleft();

        console.log("Gas used for single UniV2 swap:", gasUsed);
        assertLt(gasUsed, 200000, "Single swap should use less than 200k gas");

        vm.stopPrank();
    }

    function testGasUsageMultiHop() public {
        vm.startPrank(user1);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        uint256 gasStart = gasleft();
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );
        uint256 gasUsed = gasStart - gasleft();

        console.log("Gas used for wrap->swap combo:", gasUsed);
        assertLt(gasUsed, 300000, "Multi-hop should use less than 300k gas");

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  COMPREHENSIVE COMBINATION TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testAllExchangeCombinations() public {
        // Test all possible 2-exchange combinations with available markets
        _testExchangeCombo("Wrap->UniV2", "MON->WMON->CHOG");
        _testExchangeCombo("Wrap->UniV3", "MON->WMON->CHOG");
        _testExchangeCombo("Wrap->PancakeV3", "MON->WMON->CHOG");
        _testExchangeCombo("UniV2->Unwrap", "WMON->CHOG->WMON->MON");
        _testExchangeCombo("UniV3->Unwrap", "WMON->CHOG->WMON->MON");
        _testExchangeCombo("Kuru->Crystal", "USDC->MON->USDC");
        _testExchangeCombo("Crystal->Kuru", "MON->USDC->MON");
    }

    function _testExchangeCombo(
        string memory label,
        string memory description
    ) internal {
        console.log(
            string.concat("Testing combo: ", label, " (", description, ")")
        );

        vm.startPrank(user1);

        if (keccak256(bytes(label)) == keccak256(bytes("Wrap->UniV2"))) {
            _testWrapToUniV2();
        } else if (keccak256(bytes(label)) == keccak256(bytes("Wrap->UniV3"))) {
            _testWrapToUniV3();
        } else if (
            keccak256(bytes(label)) == keccak256(bytes("Wrap->PancakeV3"))
        ) {
            _testWrapToPancakeV3();
        } else if (
            keccak256(bytes(label)) == keccak256(bytes("UniV2->Unwrap"))
        ) {
            _testUniV2ToUnwrap();
        } else if (
            keccak256(bytes(label)) == keccak256(bytes("UniV3->Unwrap"))
        ) {
            _testUniV3ToUnwrap();
        } else if (
            keccak256(bytes(label)) == keccak256(bytes("Kuru->Crystal"))
        ) {
            _testKuruToCrystal();
        } else if (
            keccak256(bytes(label)) == keccak256(bytes("Crystal->Kuru"))
        ) {
            _testCrystalToKuru();
        }

        console.log(string.concat(label, " completed"));

        vm.stopPrank();
    }

    function _testWrapToUniV2() internal {
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1),
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );
    }

    function _testWrapToUniV3() internal {
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1),
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(1)
        );
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );
    }

    function _testWrapToPancakeV3() internal {
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1),
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            PANCAKEV3_POOL_WMON_CHOG,
            uint8(1)
        );
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            CHOG,
            0,
            program
        );
    }

    function _testUniV2ToUnwrap() internal {
        IERC20(CHOG).approve(address(router), 1000 ether);
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(1),
            uint24(3000),
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(0)
        );
        router.executeRoute(CHOG, 1000 ether, address(0), 0, program);
    }

    function _testUniV3ToUnwrap() internal {
        IERC20(CHOG).approve(address(router), 1000 ether);
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            CHOG,
            uint8(1),
            uint16(65535),
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(0),
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(0)
        );
        router.executeRoute(CHOG, 1000 ether, address(0), 0, program);
    }

    function _testKuruToCrystal() internal {
        IERC20(USDC).approve(address(router), 1000e6);
        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC,
            true,
            uint32(1000000), // correct pricePrecision
            uint256(10000000000), // correct sizePrecision
            uint8(6), // USDC decimals
            OP_PROCESS_ROUTER_ERC20,
            address(0), // MON
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap MON to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CRYSTAL,
            CRYSTAL_MARKET_MON_USDC, // WMON-USDC market
            false,
            uint256(1) // orderType
        );
        router.executeRoute(USDC, 1000e6, USDC, 0, program);
    }

    function _testCrystalToKuru() internal {
        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1), // wrap MON to WMON
            OP_PROCESS_ROUTER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_CRYSTAL,
            CRYSTAL_MARKET_MON_USDC, // WMON-USDC market
            false,
            uint256(1), // orderType
            OP_PROCESS_ROUTER_ERC20,
            USDC,
            uint8(1),
            uint16(65535),
            PT_KURU,
            KURU_MARKET_MON_USDC,
            true,
            uint32(1000000), // correct pricePrecision
            uint256(10000000000), // correct sizePrecision
            uint8(6) // USDC decimals
        );
        router.executeRoute{value: 1 ether}(
            address(0),
            1 ether,
            address(0),
            0,
            program
        );
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  FUZZ TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testFuzzWrapAmounts(uint256 amountIn) public {
        amountIn = bound(amountIn, 0.01 ether, 10 ether);

        vm.startPrank(user1);
        vm.deal(user1, amountIn + 1 ether); // extra for gas

        bytes memory program = abi.encodePacked(
            OP_PROCESS_NATIVE,
            uint8(1),
            uint16(65535),
            PT_WRAP,
            uint8(1)
        );

        uint256 wmonBefore = IERC20(WMON).balanceOf(user1);
        router.executeRoute{value: amountIn}(
            address(0),
            amountIn,
            WMON,
            0,
            program
        );
        uint256 wmonAfter = IERC20(WMON).balanceOf(user1);

        assertEq(wmonAfter - wmonBefore, amountIn, "Should wrap exact amount");
        vm.stopPrank();
    }

    function testFuzzSwapAmounts(uint256 amountIn) public {
        amountIn = bound(amountIn, 0.1 ether, 10 ether);

        vm.startPrank(user1);
        deal(WMON, user1, amountIn);
        IERC20(WMON).approve(address(router), amountIn);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        uint256 chogBefore = IERC20(CHOG).balanceOf(user1);
        router.executeRoute(WMON, amountIn, CHOG, 0, program);
        uint256 chogAfter = IERC20(CHOG).balanceOf(user1);

        assertGt(chogAfter, chogBefore, "Should receive some CHOG");
        vm.stopPrank();
    }

    function testFuzzDistributionRatios(uint16 ratio1, uint16 ratio2) public {
        ratio1 = uint16(bound(ratio1, 1000, 30000));
        ratio2 = uint16(65535 - ratio1);
        vm.assume(ratio2 > 1000);

        vm.startPrank(user1);
        deal(WMON, user1, 2 ether);
        IERC20(WMON).approve(address(router), 2 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(2),
            ratio1,
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000),
            ratio2,
            PT_UNIV3,
            UNIV3_POOL_WMON_CHOG,
            uint8(1)
        );

        uint256 chogBefore = IERC20(CHOG).balanceOf(user1);
        router.executeRoute(WMON, 2 ether, CHOG, 0, program);
        uint256 chogAfter = IERC20(CHOG).balanceOf(user1);

        assertGt(
            chogAfter,
            chogBefore,
            "Should receive CHOG from distributed swap"
        );
        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  TRADERJOE LIQUIDITY BOOK TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testTraderJoeWMONToUSDCSwap() public {
        vm.startPrank(user1);

        // Approve router to spend WMON
        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON, // Process WMON from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_LIQUIDITY_BOOK, // LiquidityBook pool type
            TRADERJOE_PAIR_WMON_USDC, // Pool address
            uint8(1) // swapForY = true (WMON -> USDC)
        );

        uint256 usdcBalanceBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute(
            WMON, // tokenIn
            1 ether, // amountIn
            USDC, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 usdcBalanceAfter = IERC20(USDC).balanceOf(user1);
        assertGt(
            usdcBalanceAfter,
            usdcBalanceBefore,
            "Should receive USDC from TraderJoe LiquidityBook swap"
        );

        vm.stopPrank();
    }

    function testTraderJoeUSDCToWMONSwap() public {
        vm.startPrank(user1);

        // Approve router to spend USDC
        IERC20(USDC).approve(address(router), 1000e6); // 1000 USDC (6 decimals)

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC, // Process USDC from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_LIQUIDITY_BOOK, // LiquidityBook pool type
            TRADERJOE_PAIR_WMON_USDC, // Pool address
            uint8(0) // swapForY = false (USDC -> WMON)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(
            USDC, // tokenIn
            1000e6, // amountIn (1000 USDC)
            WMON, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from TraderJoe LiquidityBook swap"
        );

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  PALINDROME FI TESTS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testPalindromeFiWMONToUSDCSwap() public {
        vm.startPrank(user1);

        // Approve router to spend WMON
        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON, // Process WMON from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_PALINDROME_FI, // PalindromeFi pool type
            PALINDROME_FI_POOL_WMON_USDC, // Pool address
            uint8(1) // tokenInIsBase = true (WMON is base token)
        );

        uint256 usdcBalanceBefore = IERC20(USDC).balanceOf(user1);

        router.executeRoute(
            WMON, // tokenIn
            1 ether, // amountIn
            USDC, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 usdcBalanceAfter = IERC20(USDC).balanceOf(user1);
        assertGt(
            usdcBalanceAfter,
            usdcBalanceBefore,
            "Should receive USDC from PalindromeFi swap"
        );

        vm.stopPrank();
    }

    function testPalindromeFiUSDCToWMONSwap() public {
        vm.startPrank(user1);

        // Approve router to spend USDC
        IERC20(USDC).approve(address(router), 1e6); // 1000 USDC (6 decimals)

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            USDC, // Process USDC from user
            uint8(1), // 1 distribution
            uint16(65535), // 100% allocation
            PT_PALINDROME_FI, // PalindromeFi pool type
            PALINDROME_FI_POOL_WMON_USDC, // Pool address
            uint8(0) // tokenInIsBase = false (USDC is not base token)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(
            USDC, // tokenIn
            1e6, // amountIn (1000 USDC)
            WMON, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from PalindromeFi swap"
        );

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  PRELOADED POOL TESTS (amountIn=0)  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testUniV2PreloadedWMONToCHOG() public {
        vm.startPrank(user1);

        // First, transfer WMON directly to the UniV2 pool (preloading)
        uint256 transferAmount = 1 ether;
        IERC20(WMON).transfer(UNIV2_PAIR_WMON_CHOG, transferAmount);

        // Use PROCESS_ONE_POOL opcode which triggers amountIn=0 path
        bytes memory program = abi.encodePacked(
            OP_PROCESS_ONE_POOL,
            WMON, // tokenIn (this will be detected from dir=0)
            PT_UNIV2, // UniV2 pool type
            UNIV2_PAIR_WMON_CHOG, // Pool address
            uint8(0), // Direction: token0->token1 (WMON->CHOG)
            uint24(3000) // Fee (0.3%)
        );

        uint256 chogBalanceBefore = IERC20(CHOG).balanceOf(user1);

        router.executeRoute(
            WMON, // tokenIn (declared, but actual source is preloaded)
            0, // amountIn = 0 (triggers preloaded path)
            CHOG, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 chogBalanceAfter = IERC20(CHOG).balanceOf(user1);
        assertGt(
            chogBalanceAfter,
            chogBalanceBefore,
            "Should receive CHOG from preloaded UniV2 swap (dir=0)"
        );

        vm.stopPrank();
    }

    function testUniV2PreloadedCHOGToWMON() public {
        vm.startPrank(user1);

        // First, transfer CHOG directly to the UniV2 pool (preloading)
        uint256 transferAmount = 1000 ether;
        IERC20(CHOG).transfer(UNIV2_PAIR_WMON_CHOG, transferAmount);

        // Use PROCESS_ONE_POOL opcode which triggers amountIn=0 path
        bytes memory program = abi.encodePacked(
            OP_PROCESS_ONE_POOL,
            CHOG, // tokenIn (this will be detected from dir=1)
            PT_UNIV2, // UniV2 pool type
            UNIV2_PAIR_WMON_CHOG, // Pool address
            uint8(1), // Direction: token1->token0 (CHOG->WMON)
            uint24(3000) // Fee (0.3%)
        );

        uint256 wmonBalanceBefore = IERC20(WMON).balanceOf(user1);

        router.executeRoute(
            CHOG, // tokenIn (declared, but actual source is preloaded)
            0, // amountIn = 0 (triggers preloaded path)
            WMON, // tokenOut
            0, // minAmountOut
            program
        );

        uint256 wmonBalanceAfter = IERC20(WMON).balanceOf(user1);
        assertGt(
            wmonBalanceAfter,
            wmonBalanceBefore,
            "Should receive WMON from preloaded UniV2 swap (dir=1)"
        );

        vm.stopPrank();
    }

    function testUniV2PreloadedDirectionMappingConsistency() public {
        // This test verifies that the direction mapping is consistent between
        // preloaded (amountIn=0) and regular paths

        vm.startPrank(user1);

        // Test 1: Regular path WMON->CHOG with dir=0
        IERC20(WMON).approve(address(router), 0.5 ether);
        bytes memory regularProgram = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // dir=0: token0->token1
            uint24(3000)
        );

        uint256 chogBefore1 = IERC20(CHOG).balanceOf(user1);
        router.executeRoute(WMON, 0.5 ether, CHOG, 0, regularProgram);
        uint256 chogAfter1 = IERC20(CHOG).balanceOf(user1);
        uint256 chogReceived1 = chogAfter1 - chogBefore1;

        // Test 2: Preloaded path WMON->CHOG with dir=0
        IERC20(WMON).transfer(UNIV2_PAIR_WMON_CHOG, 0.5 ether);
        bytes memory preloadedProgram = abi.encodePacked(
            OP_PROCESS_ONE_POOL,
            WMON,
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0), // dir=0: token0->token1
            uint24(3000)
        );

        uint256 chogBefore2 = IERC20(CHOG).balanceOf(user1);
        router.executeRoute(WMON, 0, CHOG, 0, preloadedProgram);
        uint256 chogAfter2 = IERC20(CHOG).balanceOf(user1);
        uint256 chogReceived2 = chogAfter2 - chogBefore2;

        // Both should receive some CHOG (amounts may differ due to slippage/state changes)
        assertGt(chogReceived1, 0, "Regular path should receive CHOG");
        assertGt(chogReceived2, 0, "Preloaded path should receive CHOG");

        console.log("Regular WMON->CHOG received:", chogReceived1);
        console.log("Preloaded WMON->CHOG received:", chogReceived2);

        vm.stopPrank();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ░░░  HELPER FUNCTIONS  ░░░
    // ═══════════════════════════════════════════════════════════════════════════════

    function testRouterStateCleanup() public {
        vm.startPrank(user1);

        IERC20(WMON).approve(address(router), 1 ether);

        bytes memory program = abi.encodePacked(
            OP_PROCESS_USER_ERC20,
            WMON,
            uint8(1),
            uint16(65535),
            PT_UNIV2,
            UNIV2_PAIR_WMON_CHOG,
            uint8(0),
            uint24(3000)
        );

        router.executeRoute(WMON, 1 ether, CHOG, 0, program);

        // Router should have zero balances after execution
        assertEq(
            IERC20(WMON).balanceOf(address(router)),
            0,
            "Router should have no WMON"
        );
        assertEq(
            IERC20(CHOG).balanceOf(address(router)),
            0,
            "Router should have no CHOG"
        );
        assertEq(address(router).balance, 0, "Router should have no MON");

        vm.stopPrank();
    }

    // Helper to get token addresses from markets (for future use)
    function getTokenAddresses()
        external
        pure
        returns (address, address, address)
    {
        return (WMON, USDC, CHOG);
    }
}
