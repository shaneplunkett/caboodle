terraform {
  required_version = ">=1.5.0"
  backend "s3" {
    bucket                      = "terraform-state"
    key                         = "homelab.tfstate"
    region                      = "auto"
    use_lockfile                = true
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    endpoints = {
      s3 = "https://7d4e6e95bf7ff3d09d92e7903193826b.r2.cloudflarestorage.com"
    }
  }
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.45"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.27"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
    unifi = {
      source  = "ubiquiti-community/unifi"
      version = "0.70.1"
    }
    incus = {
      source  = "lxc/incus"
      version = "~> 1.2"
    }

  }
}
