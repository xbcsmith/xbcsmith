#!/usr/bin/env bash
# 
find . -name "*.md" -exec format_markdown {} \; 
find . -name "*.json" -exec format_json {} \;
find . -name "*.yaml" -exec format_yaml {} \;