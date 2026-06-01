FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY target/microservicecloud-provider-0.0.1-SNAPSHOT.jar app.jar
EXPOSE 8001
ENTRYPOINT ["java", "-jar", "app.jar"]