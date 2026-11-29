#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/../infra/local"
terraform destroy -auto-approve
echo "Cluster removed."