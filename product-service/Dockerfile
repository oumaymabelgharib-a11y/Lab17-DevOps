FROM eclipse-temurin:17-jre
ARG VERSION=1.0
ENV APP_VERSION=$VERSION
WORKDIR /app
COPY target/*.jar app.jar
USER 10001
EXPOSE 8082
ENTRYPOINT ["java","-jar","app.jar"]
