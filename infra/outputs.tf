output "public_ip" {
  value = aws_instance.bench.public_ip
}

output "instance_id" {
  value = aws_instance.bench.id
}

output "ami_id" {
  value     = data.aws_ssm_parameter.dlami.value
  sensitive = true
}
