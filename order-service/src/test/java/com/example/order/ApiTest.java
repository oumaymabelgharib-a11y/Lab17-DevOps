package com.example.order;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.client.RestTemplate;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;
import static org.springframework.http.MediaType.APPLICATION_JSON;

@SpringBootTest(properties={"USER_SERVICE_URL=http://user-service:8081","PRODUCT_SERVICE_URL=http://product-service:8082"})
@AutoConfigureMockMvc
class ApiTest {
    @Autowired MockMvc api;
    @Autowired OrderApplication app;
    @Test
    void healthy() throws Exception {
        api.perform(get("/actuator/health")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("UP"));
    }

    @Test
    void list() throws Exception {
        RestTemplate client = (RestTemplate) ReflectionTestUtils.getField(app, "client");
        MockRestServiceServer server = MockRestServiceServer.createServer(client);
        server.expect(requestTo("http://user-service:8081/users")).andRespond(withSuccess("[{\"id\":1}]", APPLICATION_JSON));
        server.expect(requestTo("http://product-service:8082/products")).andRespond(withSuccess("[{\"id\":42}]", APPLICATION_JSON));
        api.perform(get("/orders")).andExpect(status().isOk())
            .andExpect(jsonPath("$[0].users[0].id").value(1))
            .andExpect(jsonPath("$[0].products[0].id").value(42));
        server.verify();
    }
}
