variable "name_prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "bedrock_foundation_model_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
