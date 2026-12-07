variable "name_prefix" {
  type = string
}

variable "documents_bucket_arn" {
  type = string
}

variable "knowledge_base_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
