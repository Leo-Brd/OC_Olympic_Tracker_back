# Étape 1 : compilation, tests et packaging avec Gradle
FROM eclipse-temurin:21-jdk-alpine AS build
WORKDIR /app

# Gradle est copié à part pour profiter du cache Docker
COPY gradlew build.gradle settings.gradle .openapi-generator-ignore ./
COPY gradle gradle
# Retire les fins de ligne Windows (CRLF), qui empêchent gradlew de s'exécuter sous Linux
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && ./gradlew --no-daemon dependencies

COPY src src
RUN ./gradlew --no-daemon test bootWar

# Étape 2 : exécution avec un JRE seul
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
RUN addgroup -S spring && adduser -S spring -G spring
COPY --from=build /app/build/libs/*.war app.war
USER spring
EXPOSE 8080
# Le WAR généré par bootWar embarque Tomcat : il se lance directement
ENTRYPOINT ["java", "-jar", "app.war"]
