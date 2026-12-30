#!/bin/zsh

# Xcode Cloud cannot interactively trust Swift package macros (TCA, Perception, etc.),
# so skip macro fingerprint validation for CI builds.
defaults write com.apple.dt.Xcode IDESkipMacroFingerprintValidation -bool YES
