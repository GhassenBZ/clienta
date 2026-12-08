import unittest

from audit_l6 import analyze_alarms, analyze_security_groups


class AnalyzeSecurityGroupsTests(unittest.TestCase):
    def test_allows_documented_public_http_and_private_egress(self):
        groups = [
            {
                "GroupName": "vikunja-alb-sg",
                "IpPermissions": [
                    {
                        "IpProtocol": "tcp",
                        "FromPort": 80,
                        "ToPort": 80,
                        "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                    }
                ],
                "IpPermissionsEgress": [
                    {
                        "IpProtocol": "tcp",
                        "FromPort": 443,
                        "ToPort": 443,
                        "PrefixListIds": [{"PrefixListId": "pl-s3"}],
                    }
                ],
            }
        ]

        self.assertEqual(analyze_security_groups(groups), [])

    def test_flags_ssh_unrestricted_ingress_and_public_egress(self):
        groups = [
            {
                "GroupName": "vikunja-backend-sg",
                "IpPermissions": [
                    {
                        "IpProtocol": "tcp",
                        "FromPort": 22,
                        "ToPort": 22,
                        "IpRanges": [{"CidrIp": "10.0.0.0/16"}],
                    },
                    {
                        "IpProtocol": "-1",
                        "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                    },
                ],
                "IpPermissionsEgress": [
                    {
                        "IpProtocol": "-1",
                        "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                    }
                ],
            }
        ]

        findings = analyze_security_groups(groups)

        self.assertEqual(len(findings), 3)
        self.assertTrue(any("SSH ingress" in finding["finding"] for finding in findings))
        self.assertTrue(any("All-protocol ingress" in finding["finding"] for finding in findings))
        self.assertTrue(any(finding["rule"] == "egress" for finding in findings))

    def test_flags_public_non_http_ingress_and_ipv6_egress(self):
        groups = [
            {
                "GroupName": "example",
                "IpPermissions": [
                    {
                        "IpProtocol": "tcp",
                        "FromPort": 8443,
                        "ToPort": 8443,
                        "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                    }
                ],
                "IpPermissionsEgress": [
                    {
                        "IpProtocol": "tcp",
                        "FromPort": 443,
                        "ToPort": 443,
                        "Ipv6Ranges": [{"CidrIpv6": "::/0"}],
                    }
                ],
            }
        ]

        findings = analyze_security_groups(groups)

        self.assertEqual(len(findings), 2)


class AnalyzeAlarmsTests(unittest.TestCase):
    def test_accepts_expected_cpu_alarms(self):
        alarms = [
            {
                "AlarmName": "vikunja-frontend-high-cpu",
                "ComparisonOperator": "GreaterThanThreshold",
                "EvaluationPeriods": 2,
                "MetricName": "CPUUtilization",
                "Namespace": "AWS/EC2",
                "Period": 300,
                "Statistic": "Average",
                "Threshold": 80.0,
                "Dimensions": [{"Name": "AutoScalingGroupName", "Value": "vikunja-frontend-asg"}],
            },
            {
                "AlarmName": "vikunja-backend-high-cpu",
                "ComparisonOperator": "GreaterThanThreshold",
                "EvaluationPeriods": 2,
                "MetricName": "CPUUtilization",
                "Namespace": "AWS/EC2",
                "Period": 300,
                "Statistic": "Average",
                "Threshold": 80.0,
                "Dimensions": [{"Name": "AutoScalingGroupName", "Value": "vikunja-backend-asg"}],
            },
            {
                "AlarmName": "vikunja-public-alb-target-4xx",
                "ComparisonOperator": "GreaterThanOrEqualToThreshold",
                "EvaluationPeriods": 1,
                "MetricName": "HTTPCode_Target_4XX_Count",
                "Namespace": "AWS/ApplicationELB",
                "Period": 60,
                "Statistic": "Sum",
                "Threshold": 1.0,
                "Dimensions": [{"Name": "LoadBalancer", "Value": "app/vikunja-alb/example"}],
            },
            {
                "AlarmName": "vikunja-internal-alb-target-4xx",
                "ComparisonOperator": "GreaterThanOrEqualToThreshold",
                "EvaluationPeriods": 1,
                "MetricName": "HTTPCode_Target_4XX_Count",
                "Namespace": "AWS/ApplicationELB",
                "Period": 60,
                "Statistic": "Sum",
                "Threshold": 1.0,
                "Dimensions": [{"Name": "LoadBalancer", "Value": "app/vikunja-internal-alb/example"}],
            },
        ]

        self.assertEqual(analyze_alarms(alarms), [])

    def test_reports_missing_and_misconfigured_alarms(self):
        alarms = [
            {
                "AlarmName": "vikunja-frontend-high-cpu",
                "ComparisonOperator": "GreaterThanThreshold",
                "EvaluationPeriods": 1,
                "MetricName": "CPUUtilization",
                "Namespace": "AWS/EC2",
                "Period": 60,
                "Statistic": "Average",
                "Threshold": 80.0,
                "Dimensions": [{"Name": "AutoScalingGroupName", "Value": "vikunja-frontend-asg"}],
            }
        ]

        findings = analyze_alarms(alarms)

        self.assertEqual(len(findings), 4)
        self.assertTrue(any("missing" in finding["finding"] for finding in findings))
        self.assertTrue(any("unexpected settings" in finding["finding"] for finding in findings))


if __name__ == "__main__":
    unittest.main()
