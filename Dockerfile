FROM dart:stable AS build
WORKDIR /app
COPY backend/server.dart ./server.dart
RUN dart compile exe server.dart -o server

FROM dart:stable
WORKDIR /app
COPY --from=build /app/server /app/server
ENV PORT=8080
ENV BIND_ADDRESS=0.0.0.0
EXPOSE 8080
CMD ["/app/server"]