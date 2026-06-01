FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY target/microservicecloud-gateway-0.0.1-SNAPSHOT.jar app.jar
EXPOSE 9527
ENTRYPOINT ["java", "-jar", "app.jar"]