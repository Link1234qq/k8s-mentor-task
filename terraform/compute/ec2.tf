data "aws_region" "current" {}

locals {
  join_param_name = "/${var.cluster_name}/join-command"

  common_user_data = templatefile("${path.module}/scripts/common.sh.tpl", {
    k8s_version = var.k8s_version
  })
}

# Ubuntu 24.04 LTS (Canonical), latest image
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# ---------- control plane ----------
resource "aws_instance" "control_plane" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.control_plane_instance_type
  subnet_id              = var.private_subnet_ids[0]
  vpc_security_group_ids = [var.nodes_sg_id]
  iam_instance_profile   = var.control_plane_instance_profile

  user_data = join("\n", [
    local.common_user_data,
    templatefile("${path.module}/scripts/control-plane.sh.tpl", {
      cluster_name      = var.cluster_name
      region            = data.aws_region.current.region
      pod_cidr          = var.pod_cidr
      calico_version    = var.calico_version
      ccm_chart_version = var.ccm_chart_version
      join_param_name   = local.join_param_name

      traefik_chart_version = var.traefik_chart_version
      worker_count          = var.worker_count
      allowed_cidr_blocks   = var.allowed_cidr_blocks
    }),
  ])
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  tags = {
    Name                                        = "${var.cluster_name}-control-plane"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  }
}

# ---------- workers ----------
resource "aws_instance" "worker" {
  count = var.worker_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.worker_instance_type
  subnet_id              = var.private_subnet_ids[count.index % length(var.private_subnet_ids)]
  vpc_security_group_ids = [var.nodes_sg_id]
  iam_instance_profile   = var.node_instance_profile

  user_data = join("\n", [
    local.common_user_data,
    templatefile("${path.module}/scripts/worker.sh.tpl", {
      region           = data.aws_region.current.region
      join_param_name  = local.join_param_name
      control_plane_ip = aws_instance.control_plane.private_ip
    }),
  ])
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  tags = {
    Name                                        = "${var.cluster_name}-worker-${count.index}"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  }

  depends_on = [aws_instance.control_plane]
}
