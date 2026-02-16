#!/bin/bash

CONTAINER="amn-wg"
IMAGE="amn-img"


my_ip=$(ifconfig | grep -A5 -E '^en|eth[0-9]+' | grep -E 'inet ' | awk '{print $2}')
if [ -z "$my_ip" ]; then
    my_ip="192.168.168.43"
fi
my_dns=$(nslookup server | grep Server | awk '{ print $2}')
if [ -z "$my_dns" ]; then
    my_dns="192.168.168.43"
fi
proj_dir=$(pwd)

cont_list=$(docker container ls -a --format='table {{.ID}} {{.Names}} {{.Image}} {{.Status}}' --filter name=$CONTAINER | awk 'NR >= 2 { print $1"|"$2"|"$3"|"$4 }')
IMAGE_FNAME=""
NAME=$0


function usage() {
    echo "$NAME  -f -i image_file_name -c container_name"
    echo "    -a load from image"
    echo "    -f load from docker file"
    exit 1
}
#
#   Stop and remove containers
#
function clear_cont() {
    local cont_list=$*
    local container
    local image
    if [ -z $cont_list ]; then
        exit
    fi

    for container in $cont_list; 
    do
        status=$(echo $container | awk -F '|' '{print $4}')
        image=$(echo $container | awk -F '|' '{print $3}')
        id=$(echo $container | awk -F '|' '{print $1}')
        # IMAGE_FNAME=$(echo $container | awk -F "|" '{print $2}')
        # echo "Fond container id=$id, image=$image"
        
        if [ "$status" == "Up" ]; then
            docker container stop $id  2>&1 > /dev/null 
        fi
        docker container rm $id 2>&1 > /dev/null 
    done
    echo "$image"
}

#
#   Parse input pare  meters
#
if [ $# -eq 0 ]; then
    usage
fi

while [ $# -gt 0 ]; do
  case "$1" in
    -i) 
        shift 
        IMAGE_FNAME=$1
        shift
        break
        ;;
    -f)  
        shift #opt_o=${1#*=}; shift ;;
        ;;
    *)  
        usage  
        ;;
  esac
done

# if [ ! -e "$proj_dir/config" ]; then
#     echo "WARN:  Configuration files dir not exist. Creating"
#     mkdir "$proj_dir/config"
# fi

configs=$(IFS="\n" ; find config -name "*.conf") 
if [ -z "$configs" ]; then
    echo "VPN configuration not found. In config/ sub directory. " 
    exit 2
fi

if [ -z "$IMAGE_FNAME" ]; then
    #
    #   Clear containers and image
    #
    echo "Container list: $cont_list"
    image_id=$(clear_cont $cont_list)

    if [ ! -z $image_id ]; then
        docker image rm $image_id
    fi
    #
    #   Build image
    #
    docker build -t "$IMAGE" "$proj_dir"
else

    image_id=$(clear_cont $cont_list)
    if [ ! -z $image_id ]; then
        docker image rm $image_id
    fi
    docker load -i "$IMAGE_FNAME"
    # IMAGE docker image ls --format='table {{.ID}} {{.Repository}} {{.Tag}} {{.CreatedAt}}' | grep amn-img 
fi

set -x

docker run --restart always --name $CONTAINER -d \
    --cap-add=SYS_MODULE \
    --cap-add=NET_ADMIN \
    --dns $my_dns \
    --privileged \
    --device=/dev/net/tun:/dev/net/tun \
    --sysctl="net.ipv4.conf.all.src_valid_mark=1" \
    --sysctl="net.ipv4.ip_forward=1" \
    -p 5213:8888 \
    -e "HOST_IP=$my_ip" \
    -v "$proj_dir"/config:/config \
    -v /sys:/sys:rw \
    -v /dev:/dev:rw \
    $IMAGE
