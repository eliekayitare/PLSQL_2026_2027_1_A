#!/bin/bash
# Start Traffic Manager UI
# Usage: ./start.sh
set -e
echo "Traffic Manager UI"
echo "=================="
echo "Make sure Oracle Docker container is running:"
echo "  docker start tm-oracle   (if stopped)"
echo ""
cd "$(dirname "$0")"
pip3 install oracledb flask flask-cors requests -q 2>/dev/null
echo "Starting server on http://localhost:5050 ..."
python3 server.py
