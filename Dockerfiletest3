FROM alpine:latest

RUN apk add --no-cache \
    xvfb \
    x11vnc \
    openbox \
    tint2 \
    pcmanfm \
    xfce4-terminal \
    adwaita-icon-theme \
    font-dejavu

EXPOSE 5900

CMD ["sh", "-c", "Xvfb :0 -screen 0 1280x800x24 & sleep 1 && DISPLAY=:0 openbox & DISPLAY=:0 tint2 & DISPLAY=:0 pcmanfm --desktop & exec x11vnc -display :0 -forever -nopw -shared"]
