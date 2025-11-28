// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/entrypoint/KuruFlowEntrypoint.sol";

contract DeployKuruFlowEntrypoint is Script {
    function run() external {
        // Get KuruFlow router address from environment
        address kuruFlowRouter = vm.envAddress("KURU_FLOW_ADDRESS");
        require(kuruFlowRouter != address(0), "KURU_FLOW_ADDRESS not set");

        // Get owner address from environment (defaults to deployer if not set)
        address owner = vm.envOr("ENTRYPOINT_OWNER", vm.addr(vm.envUint("GOV_PRIVATE_KEY")));
        require(owner != address(0), "Invalid owner address");

        // Get deployer private key
        uint256 deployerPrivateKey = vm.envUint("GOV_PRIVATE_KEY");

        // Start broadcast
        vm.startBroadcast(deployerPrivateKey);

        // Deploy KuruFlowEntrypoint
        KuruFlowEntrypoint entrypoint = new KuruFlowEntrypoint(owner, kuruFlowRouter);

        // Log deployment info
        console.log("==========================================");
        console.log("KuruFlowEntrypoint Deployment");
        console.log("==========================================");
        console.log("Owner:", owner);
        console.log("KuruFlow Router:", kuruFlowRouter);
        console.log("Entrypoint deployed at:", address(entrypoint));
        console.log("Deployed by:", vm.addr(deployerPrivateKey));
        console.log("==========================================");

        vm.stopBroadcast();
    }
}
