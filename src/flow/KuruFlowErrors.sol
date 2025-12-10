// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library KuruFlowErrors {
    error Paused();
    error ApproveResetFailed();
    error ApproveFailed();
    error InvalidOpCode();
    error InvalidTokenForWrap();
    error InvalidTokenForUnwrap();
    error InvalidPoolType();
    error UniV3CallbackMissed();
    error UniV4CallbackMissed();
    error ZeroRouterBalance();
    error TokenMismatch();
    error InsufficientNativeBalance();
    error SlippageExceeded();
    error NativeSendFailed();
    error UniV3CallbackInvalidSource();
    error UniV3CallbackNegativeAmount();
    error UniV4CallbackInvalidSource();
    error Uint96Overflow();
    error InvalidCaller();
    error InvalidTokenIn();
}