terraform {
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
    }
  }
  required_version = ">=1.8.4"
}

provider "yandex" {
  zone = "ru-central1-b"
}

resource "yandex_vpc_network" "network1" {
    name = "network1"
}

resource "yandex_vpc_subnet" "subnet1" {
  name           = "subnet1"
  zone           = "ru-central1-b"
  network_id     = yandex_vpc_network.network1.id
  v4_cidr_blocks = ["172.24.8.0/24"]
}

resource "yandex_compute_instance" "vm" {
  count = 2

  name = "vm${count.index}"
  platform_id = "standart-v1"
  zone = "ru-central1-b"
  
  boot_disk {
    initialize_params {
        image_id = "fd87j6d92jlrbjqbl32q"
        size = 8
    }
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.subnet1.id
    nat = true
  }

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }

  metadata = { ssh-keys = "ubuntu:${file("~/.ssh/id_ed25519.pub")}"}
}

resource "yandex_lb_target_group" "group1" {
  name = "target-group1"
  
  dynamic "target" {
    for_each = yandex_compute_instance.vm
    content {
      subnet_id = yandex_vpc_subnet.subnet1.id
      address   = target.value.network_interface[0].ip_address
    }
  }
}

resource "yandex_lb_network_load_balancer" "balancer1" { 
  name = "balancer1"
  deletion_protection = "false"

  listener {
    name = "my-lb1"
    port = 80
    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.group1.id

    healthcheck {
      name = "http"
      http_options {
        port = 80
        path = "/"
      }
    }
  }
}