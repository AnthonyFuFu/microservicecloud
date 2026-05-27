FROM openjdk:21-jdk-slim
WORKDIR /app
COPY target/microservicecloud-eureka-0.0.1-SNAPSHOT.jar app.jar
EXPOSE 7001
ENTRYPOINT ["java", "-jar", "app.jar"]