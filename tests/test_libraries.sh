#!/bin/bash
# Keep the original command for scripts that use Bash.
exec python3 "$(dirname "$0")/test_libraries.py" "$@"
