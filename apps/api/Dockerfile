FROM eclipse-temurin:21-jdk AS build
WORKDIR /workspace
COPY gradlew settings.gradle build.gradle ./
COPY gradle ./gradle
COPY src ./src
RUN ./gradlew --no-daemon bootJar

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN useradd --system --uid 10001 --create-home corplens
COPY --from=build /workspace/build/libs/*.jar app.jar
USER corplens
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
