package com.example.order;

import java.util.List;
import java.util.Map;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestTemplate;
import org.springframework.boot.web.client.RestTemplateBuilder;
import org.springframework.beans.factory.annotation.Value;
import java.time.Duration;

@SpringBootApplication
@RestController
public class OrderApplication {
    public static void main(String[] args) {
        SpringApplication.run(OrderApplication.class, args);
    }

    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "UP");
    }

    private final RestTemplate client;
    private final String users;
    private final String products;

    public OrderApplication(RestTemplateBuilder builder, @Value("${USER_SERVICE_URL}") String users,
                            @Value("${PRODUCT_SERVICE_URL}") String products) {
        this.client = builder.connectTimeout(Duration.ofSeconds(3)).readTimeout(Duration.ofSeconds(5)).build();
        this.users = users;
        this.products = products;
    }

    @GetMapping("/orders")
    public List<Map<String, Object>> orders() {
        return List.of(Map.of("orderId", 101,
                "users", client.getForObject(users + "/users", Object[].class),
                "products", client.getForObject(products + "/products", Object[].class)));
    }
}
