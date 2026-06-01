FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY target/microservicecloud-config-0.0.1-SNAPSHOT.jar app.jar
EXPOSE 8888
ENTRYPOINT ["java", "-jar", "app.jar"]