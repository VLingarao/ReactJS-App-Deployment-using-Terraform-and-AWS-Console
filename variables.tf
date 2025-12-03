variable "ami_id" {
  description = "AMI ID for EC2"
  type        = string
  default = "ami-0a90-your-ami-id"
}

variable "key_name" {
  description = "SSH key name"
  type        = string
  default = "your_aws_ssh_key"
}

variable "instance_type" {
  default = "t3.micro"
}
