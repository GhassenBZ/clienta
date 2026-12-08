#!/usr/bin/env python3
"""Read-only AWS audit for Vikunja L6 security and monitoring evidence."""

from __future__ import annotations

import argparse
import json
import sys
from typing import Any


EXPECTED_ALARMS = {
    "vikunja-frontend-high-cpu": {
        "fields": {
            "ComparisonOperator": "GreaterThanThreshold",
            "EvaluationPeriods": 2,
            "MetricName": "CPUUtilization",
            "Namespace": "AWS/EC2",
            "Period": 300,
            "Statistic": "Average",
            "Threshold": 80.0,
        },
        "dimensions": {"AutoScalingGroupName": "vikunja-frontend-asg"},
    },
    "vikunja-backend-high-cpu": {
        "fields": {
            "ComparisonOperator": "GreaterThanThreshold",
            "EvaluationPeriods": 2,
            "MetricName": "CPUUtilization",
            "Namespace": "AWS/EC2",
            "Period": 300,
            "Statistic": "Average",
            "Threshold": 80.0,
        },
        "dimensions": {"AutoScalingGroupName": "vikunja-backend-asg"},
    },
    "vikunja-public-alb-target-4xx": {
        "fields": {
            "ComparisonOperator": "GreaterThanOrEqualToThreshold",
            "EvaluationPeriods": 1,
            "MetricName": "HTTPCode_Target_4XX_Count",
            "Namespace": "AWS/ApplicationELB",
            "Period": 60,
            "Statistic": "Sum",
            "Threshold": 1.0,
        },
        "dimensions": {"LoadBalancer": None},
    },
    "vikunja-internal-alb-target-4xx": {
        "fields": {
            "ComparisonOperator": "GreaterThanOrEqualToThreshold",
            "EvaluationPeriods": 1,
            "MetricName": "HTTPCode_Target_4XX_Count",
            "Namespace": "AWS/ApplicationELB",
            "Period": 60,
            "Statistic": "Sum",
            "Threshold": 1.0,
        },
        "dimensions": {"LoadBalancer": None},
    },
}
EXPECTED_LOG_GROUPS = {
    "/clienta/vikunja/frontend",
    "/clienta/vikunja/backend",
}


def _is_public_destination(permission: dict[str, Any]) -> bool:
    return any(
        entry.get("CidrIp") == "0.0.0.0/0"
        for entry in permission.get("IpRanges", [])
    ) or any(
        entry.get("CidrIpv6") == "::/0"
        for entry in permission.get("Ipv6Ranges", [])
    )


def _covers_port(permission: dict[str, Any], port: int) -> bool:
    if permission.get("IpProtocol") == "-1":
        return True
    from_port = permission.get("FromPort")
    to_port = permission.get("ToPort")
    return from_port is not None and to_port is not None and from_port <= port <= to_port


def _is_documented_http_rule(permission: dict[str, Any]) -> bool:
    return (
        permission.get("IpProtocol") in ("tcp", "6")
        and permission.get("FromPort") == 80
        and permission.get("ToPort") == 80
    )


def analyze_security_groups(groups: list[dict[str, Any]]) -> list[dict[str, str]]:
    """Return policy findings without making AWS calls."""
    findings: list[dict[str, str]] = []
    for group in groups:
        group_name = group.get("GroupName", group.get("GroupId", "unknown"))
        for permission in group.get("IpPermissions", []):
            if permission.get("IpProtocol") in ("tcp", "6") and _covers_port(permission, 22):
                findings.append(
                    {
                        "severity": "high",
                        "security_group": group_name,
                        "rule": "ingress",
                        "finding": "SSH ingress is configured; this project requires no SSH access.",
                    }
                )
            if permission.get("IpProtocol") == "-1":
                findings.append(
                    {
                        "severity": "high",
                        "security_group": group_name,
                        "rule": "ingress",
                        "finding": "All-protocol ingress is configured; restrict it to required ports and sources.",
                    }
                )
            elif _is_public_destination(permission) and not _is_documented_http_rule(permission):
                findings.append(
                    {
                        "severity": "high",
                        "security_group": group_name,
                        "rule": "ingress",
                        "finding": "Public ingress exists outside the documented HTTP listener.",
                    }
                )

        for permission in group.get("IpPermissionsEgress", []):
            if _is_public_destination(permission):
                findings.append(
                    {
                        "severity": "high",
                        "security_group": group_name,
                        "rule": "egress",
                        "finding": "Egress targets the entire public internet instead of approved endpoints.",
                    }
                )
    return findings


def analyze_alarms(alarms: list[dict[str, Any]]) -> list[dict[str, str]]:
    findings: list[dict[str, str]] = []
    alarms_by_name = {alarm["AlarmName"]: alarm for alarm in alarms}
    for name, specification in EXPECTED_ALARMS.items():
        alarm = alarms_by_name.get(name)
        if alarm is None:
            findings.append(
                {
                    "severity": "medium",
                    "security_group": "",
                    "rule": "monitoring",
                    "finding": f"Expected alarm is missing: {name}.",
                }
            )
            continue
        dimensions = {
            dimension["Name"]: dimension["Value"]
            for dimension in alarm.get("Dimensions", [])
        }
        mismatches = [
            field
            for field, value in specification["fields"].items()
            if alarm.get(field) != value
        ]
        for field, value in specification["dimensions"].items():
            if not dimensions.get(field) or (value is not None and dimensions[field] != value):
                mismatches.append(field)
        if mismatches:
            findings.append(
                {
                    "severity": "medium",
                    "security_group": "",
                    "rule": "monitoring",
                    "finding": f"Alarm {name} has unexpected settings: {', '.join(mismatches)}.",
                }
            )
    return findings


def collect_audit(session: Any, vpc_id: str | None = None) -> dict[str, Any]:
    ec2 = session.client("ec2")
    logs = session.client("logs")
    cloudwatch = session.client("cloudwatch")

    if vpc_id is None:
        vpcs = ec2.describe_vpcs(
            Filters=[{"Name": "tag:Project", "Values": ["vikunja"]}]
        )["Vpcs"]
        if len(vpcs) != 1:
            raise ValueError(
                f"Expected exactly one VPC tagged Project=vikunja; found {len(vpcs)}. "
                "Pass --vpc-id to select the intended VPC."
            )
        vpc_id = vpcs[0]["VpcId"]

    groups = ec2.describe_security_groups(
        Filters=[
            {"Name": "vpc-id", "Values": [vpc_id]},
            {"Name": "tag:Project", "Values": ["vikunja"]},
        ]
    )["SecurityGroups"]
    alarms = cloudwatch.describe_alarms(AlarmNamePrefix="vikunja-")[
        "MetricAlarms"
    ]
    log_groups = logs.describe_log_groups(
        logGroupNamePrefix="/clienta/vikunja/"
    )["logGroups"]

    log_status: list[dict[str, Any]] = []
    for log_group in log_groups:
        streams = logs.describe_log_streams(
            logGroupName=log_group["logGroupName"],
            orderBy="LastEventTime",
            descending=True,
            limit=1,
        )["logStreams"]
        latest_event = streams[0].get("lastEventTimestamp") if streams else None
        log_status.append(
            {
                "name": log_group["logGroupName"],
                "latest_event_timestamp_ms": latest_event,
                "has_events": latest_event is not None,
            }
        )

    findings = analyze_security_groups(groups)
    findings.extend(analyze_alarms(alarms))
    if not groups:
        findings.append(
            {
                "severity": "medium",
                "security_group": "",
                "rule": "security",
                "finding": "No project-tagged security groups were found in the selected VPC.",
            }
        )
    log_group_names = {group["name"] for group in log_status}
    for expected in sorted(EXPECTED_LOG_GROUPS - log_group_names):
        findings.append(
            {
                "severity": "medium",
                "security_group": "",
                "rule": "logging",
                "finding": f"Expected log group is missing: {expected}.",
            }
        )
    for group in log_status:
        if not group["has_events"]:
            findings.append(
                {
                    "severity": "medium",
                    "security_group": "",
                    "rule": "logging",
                    "finding": f"No log events have arrived in {group['name']}.",
                }
            )

    return {
        "region": session.region_name,
        "vpc_id": vpc_id,
        "security_groups": [
            {
                "id": group["GroupId"],
                "name": group["GroupName"],
                "ingress_rule_count": len(group.get("IpPermissions", [])),
                "egress_rule_count": len(group.get("IpPermissionsEgress", [])),
            }
            for group in groups
        ],
        "alarms": [
            {
                "name": alarm["AlarmName"],
                "state": alarm["StateValue"],
                "threshold": alarm.get("Threshold"),
                "evaluation_periods": alarm.get("EvaluationPeriods"),
            }
            for alarm in alarms
        ],
        "log_groups": log_status,
        "findings": findings,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--region", default="us-east-1")
    parser.add_argument("--profile", help="AWS CLI profile, if not using environment credentials.")
    parser.add_argument("--vpc-id", help="Select a VPC explicitly instead of using the Project tag.")
    parser.add_argument("--output", help="Write the JSON report to this local path.")
    args = parser.parse_args()

    import boto3
    from botocore.exceptions import BotoCoreError, ClientError, ProfileNotFound

    try:
        session = boto3.Session(profile_name=args.profile, region_name=args.region)
        report = collect_audit(session, args.vpc_id)
    except (BotoCoreError, ClientError, ProfileNotFound, ValueError) as error:
        print(f"L6 audit failed: {error}", file=sys.stderr)
        return 2

    rendered = json.dumps(report, indent=2, sort_keys=True)
    if args.output:
        with open(args.output, "w", encoding="utf-8") as report_file:
            report_file.write(rendered + "\n")
        print(f"Audit report written to {args.output}")
    else:
        print(rendered)
    return 1 if report["findings"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
