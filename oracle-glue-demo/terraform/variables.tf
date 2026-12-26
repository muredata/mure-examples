variable "region" {
  description = "AWS Region to deploy into."
  type        = string
  default     = "eu-west-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-\\d$", var.region))
    error_message = "region must be an AWS Region name such as eu-west-1."
  }
}

variable "prefix" {
  description = "Start of every resource name: region code and project, for example euw1-ogd gives vpc-euw1-ogd-dev."
  type        = string
  default     = "euw1-ogd"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.prefix)) && length(var.prefix) <= 10
    error_message = "prefix must be at most 10 characters: lowercase letters and digits, separated by single hyphens."
  }
}

variable "postfix" {
  description = "End of every resource name: the environment, for example dev."
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z0-9]{1,5}$", var.postfix))
    error_message = "postfix must be 1-5 lowercase letters or digits."
  }
}

variable "vpc_cidr" {
  description = "VPC range (/16 to /24)."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr)) && try(tonumber(split("/", var.vpc_cidr)[1]) >= 16 && tonumber(split("/", var.vpc_cidr)[1]) <= 24, false)
    error_message = "vpc_cidr must be an IPv4 range between /16 and /24."
  }
}

variable "oracle_instance_type" {
  description = "EC2 instance type for Oracle. Must be x86_64 with at least 2 vCPU and 2 GB of memory."
  type        = string
  default     = "t3.large"
}

variable "enable_schedules" {
  description = "Run the weekly and daily loads on a schedule. Off by default: start them with demo.sh."
  type        = bool
  default     = false
}

variable "weekly_schedule" {
  description = "When the weekly load runs (UTC)."
  type        = string
  default     = "cron(0 3 ? * MON *)"
}

variable "daily_schedule" {
  description = "When the daily load runs (UTC)."
  type        = string
  default     = "cron(0 4 * * ? *)"
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}
