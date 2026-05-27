FROM openjdk:21-jdk-slim
WORKDIR /app
COPY target/microservicecloud-consumer-0.0.1-SNAPSHOT.jar app.jar
EXPOSE 9001
ENTRYPOINT ["java", "-jar", "app.jar"]