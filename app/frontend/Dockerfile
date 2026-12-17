FROM nginx:1.27-alpine
ENV BACKEND_HOST=backend BACKEND_PORT=5000
COPY default.conf.template /etc/nginx/templates/default.conf.template
COPY index.html /usr/share/nginx/html/index.html
EXPOSE 80
