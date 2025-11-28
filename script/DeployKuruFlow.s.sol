// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import "forge-std/Script.sol";
import "forge-std/Test.sol";

import { KuruFlowRouter } from "src/flow/KuruFlow.sol";

contract DeployKuruFlowScript is Test {
    function run() external {
        console.log("\n=== DEPLOYING KURU FLOW ROUTER ===\n");

        uint256 deployerPrivateKey = vm.envUint("GOV_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("Deployer address: \t\t\t\t", deployer);

        address wmonAddress = vm.envAddress("WMON_ADDRESS");

        require(wmonAddress != address(0), "WMON_ADDRESS is not set");

        console.log("Using WMON deployed at: \t\t\t", wmonAddress);
        console.log("\n");

        console.log("Deploying from deployer Account...");

        vm.startBroadcast(deployerPrivateKey);

        KuruFlowRouter kuruFlowRouter = new KuruFlowRouter(wmonAddress);

        vm.stopBroadcast();

        console.log("Contracts deployed by deployer:");
        console.log("KuruFlowRouter: \t\t\t\t", address(kuruFlowRouter));
        console.log("\n");
    }
}
