#!/bin/bash

CONTAINER="amnezia-vpn"
OLD_CONTAINER="amn-wg"
IMAGE="amn-img"
proj_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || exit 1

usage() {
    printf 'Использование: %s [-f | -i файл | -h]\n' "$0"
    printf '  -f         Собрать образ и запустить контейнер\n'
    printf '  -i файл    Загрузить образ из файла и запустить контейнер\n'
}

build_image() {
    docker build -t "$IMAGE" "$proj_dir"
}

run_container() {
    local replace=${1:-} existing= was_running= legacy_running
    docker image inspect "$IMAGE" >/dev/null || return 1
    if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
        existing=$CONTAINER
    elif legacy_running=$(docker container inspect --format '{{.State.Running}}' "$OLD_CONTAINER" 2>/dev/null); then
        if [ "$replace" = yes ] || [ "$legacy_running" = true ]; then
            existing=$OLD_CONTAINER
        fi
    fi
    if [ -n "$existing" ] && [ "$replace" != yes ]; then
        printf 'Контейнер %s уже существует. Выберите пункт 3 или 4.\n' "$existing" >&2
        return 1
    fi
    if [ -z "$(find "$proj_dir/config" -name '*.conf' -print -quit 2>/dev/null)" ]; then
        printf 'В каталоге %s/config не найден файл конфигурации VPN (*.conf).\n' "$proj_dir" >&2
        return 2
    fi

    local my_ip my_dns
    my_ip=${HOST_IP:-}
    if [ -z "$my_ip" ]; then
        my_ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '
            { for (i = 1; i < NF; i++) if ($i == "src") { print $(i + 1); exit } }
        ')
    fi
    if [ -z "$my_ip" ]; then
        printf 'Не удалось определить IPv4-адрес хоста. Укажите его через HOST_IP.\n' >&2
        return 2
    fi
    my_dns=$(nslookup server | awk '/^Server:/ && !found { print $2; found = 1 }')

    local -a options=(
        --restart always --name "$CONTAINER"
        --cap-add=SYS_MODULE
        --cap-add=NET_ADMIN
        --dns "${my_dns:-192.168.168.43}"
        --privileged
        --device=/dev/net/tun:/dev/net/tun
        --sysctl="net.ipv4.conf.all.src_valid_mark=1"
        --sysctl="net.ipv4.ip_forward=1"
        -p "5213:8888"
        -p "2080:1080"
        -e "HOST_IP=$my_ip"
        -e AWG_PROBE_HOSTS
        -e SOCKS_USERNAME
        -e SOCKS_PASSWORD
        -v "$proj_dir/config:/config"
        -v /sys:/sys:rw
        -v /dev:/dev:rw
        "$IMAGE"
    )
    if [ -z "$existing" ]; then
        docker run -d "${options[@]}"
        return $?
    fi

    local backup="$existing-backup-$$" new_id
    was_running=$(docker container inspect --format '{{.State.Running}}' "$existing") || return 1
    docker container rename "$existing" "$backup" || return 1
    if { [ "$was_running" != true ] || docker container stop "$backup"; } &&
        new_id=$(docker container create "${options[@]}") &&
        docker container start "$new_id"; then
        docker container rm "$backup"
        return $?
    fi

    printf 'Не удалось запустить новый контейнер. Восстанавливаю %s.\n' "$existing" >&2
    if [ -n "$new_id" ]; then
        docker container rm "$new_id" || return 1
    fi
    docker container rename "$backup" "$existing" || return 1
    if [ "$was_running" = true ]; then
        docker container start "$existing" || return 1
    fi
    return 1
}

restart_container() {
    if ! docker container inspect "$CONTAINER" >/dev/null 2>&1 &&
        docker container inspect "$OLD_CONTAINER" >/dev/null 2>&1; then
        docker container rename "$OLD_CONTAINER" "$CONTAINER" || return 1
    fi
    docker container restart "$CONTAINER"
}

if [ "$#" -gt 0 ]; then
    case "$1:$#" in
        -f:1) build_image && run_container ;;
        -i:2) docker load -i "$2" && run_container ;;
        -h:1|--help:1) usage ;;
        *) usage >&2; exit 1 ;;
    esac
    exit $?
fi

printf '1. Собрать Docker-образ %s\n' "$IMAGE"
printf '2. Запустить контейнер %s из существующего образа\n' "$CONTAINER"
printf '3. Перезапустить существующий контейнер\n'
printf '4. Пересобрать образ и пересоздать контейнер\n'
printf '0. Выход\n'

while printf 'Выберите действие [0–4]: ' && IFS= read -r choice; do
    case "$choice" in
        1) build_image; exit $? ;;
        2) run_container; exit $? ;;
        3) restart_container; exit $? ;;
        4) build_image && run_container yes; exit $? ;;
        0) exit 0 ;;
        *) printf 'Введите число от 0 до 4.\n' >&2 ;;
    esac
done
