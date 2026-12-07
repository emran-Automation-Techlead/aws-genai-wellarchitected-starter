variable "name_prefix" {
  type = string
}

variable "monthly_budget_usd" {
  type = number
}

variable "alarm_email" {
  type = string
}

variable "documents_bucket_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
