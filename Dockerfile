# FROM isonecom/amneziawg-client:latest
FROM amneziavpn/amneziawg-go
LABEL maintainer="artem.belyaev@gmail.com"

WORKDIR /app

RUN  apk add --update --no-cache libarchive-tools tinyproxy supervisor flock util-linux 
RUN  apk add --no-cache iftop vnstat tcpdump
RUN apk add --no-cache microsocks telemt --repository=http://dl-cdn.alpinelinux.org/alpine/edge/testing/

EXPOSE 8888
EXPOSE 1080

COPY root /

RUN chmod +x /usr/sbin/log /usr/sbin/var /usr/sbin/echoip \
	&& chmod +x /app/healthcheck.sh /app/entrypoint.sh 
RUN chmod +x /usr/sbin/resolvconf
    

HEALTHCHECK --interval=60s --timeout=30s --start-period=15s \  
    CMD /bin/sh /app/healthcheck.sh

VOLUME [ "/config" ]

ENTRYPOINT [ "/app/entrypoint.sh" ]

