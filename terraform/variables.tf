variable "region" {
  description = "Regiao da AWS"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefixo usado no nome de todos os recursos"
  type        = string
  default     = "projeto-ed-lab"
}

variable "availability_zones" {
  description = "As 2 AZs usadas (fixas, para o resultado nao mudar se a AWS criar uma AZ nova)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Informe exatamente 2 AZs."
  }
}

variable "vpc_cidr" {
  description = "CIDR da VPC (a AWS aceita de /16 a /28)"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDRs das 2 subnets publicas (uma por AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "Informe exatamente 2 CIDRs, um por AZ."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDRs das 2 subnets privadas (uma por AZ)"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "Informe exatamente 2 CIDRs, um por AZ."
  }
}

variable "instance_type" {
  description = "Tipo das instancias do Auto Scaling Group"
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimo de instancias no ASG"
  type        = number
  default     = 2
}

variable "asg_desired_capacity" {
  description = "Quantidade desejada de instancias no ASG"
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximo de instancias no ASG"
  type        = number
  default     = 4
}

variable "cpu_target" {
  description = "Meta de CPU media (%) da politica de target tracking"
  type        = number
  default     = 50
}
