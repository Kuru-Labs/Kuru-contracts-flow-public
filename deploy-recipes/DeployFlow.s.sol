//SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";
import {KuruFlowRouter} from "../src/flow/KuruFlow.sol";
import {KuruFlowEntrypoint} from "../src/entrypoint/KuruFlowEntrypoint.sol";

contract DeployFlow is Script {
    function run() public {
        console.log("Deploying Flow...");
        string memory root = vm.projectRoot();
        string memory path = string.concat(root, "/deploy-recipes/deployments.json");
        string memory json = vm.readFile(path);
        string memory rpcUrl = vm.parseJsonString(json, ".rpc_url");
        address wmonAddress = vm.parseJsonAddress(json, ".WMON");
        address flowOwner = vm.parseJsonAddress(json, ".owner");
        require(flowOwner != address(0), "Flow owner is not set");
        require(wmonAddress != address(0), "WMON is not set");
        vm.createSelectFork(rpcUrl);
        vm.startBroadcast();
        KuruFlowRouter kuruFlowRouter = new KuruFlowRouter(wmonAddress);
        KuruFlowEntrypoint kuruFlowEntrypoint = new KuruFlowEntrypoint(flowOwner, address(kuruFlowRouter));
        vm.stopBroadcast();
        console.log("KuruFlowRouter deployed to: ", address(kuruFlowRouter));
        console.log("KuruFlowEntrypoint deployed to: ", address(kuruFlowEntrypoint));
        vm.writeJson(vm.toString(address(kuruFlowRouter)), path, ".KuruFlowRouter");
        vm.writeJson(vm.toString(address(kuruFlowEntrypoint)), path, ".KuruFlowEntrypoint");
    }
}