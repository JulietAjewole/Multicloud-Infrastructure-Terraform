# Azure Security Notes

## Database backups

The PostgreSQL Flexible Server is configured for geo-redundant backups. Confirm that the selected Azure region supports this option and that the additional backup-storage charges and cross-region data residency are acceptable before deployment.

## Public subnet network security

The public subnet has no compute resources; the Azure Load Balancer frontend is not hosted inside that subnet. Its subnet NSG therefore does not need a broad Internet-to-port-80 allow rule. The rule was removed so the subnet does not permit unnecessary inbound HTTP. If compute is later placed in this subnet, add narrowly scoped ingress rules based on the actual architecture.

The application VM disables extension operations and uses cloud-init through custom data for bootstrap. This intentionally prevents later VM extension installation; evaluate that operational constraint before deployment.
