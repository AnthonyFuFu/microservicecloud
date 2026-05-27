package com.anthonyfu.provider.config;

import org.springframework.amqp.core.*;
import org.springframework.amqp.support.converter.Jackson2JsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class RabbitMQConfig {

    // Exchange 名稱
    public static final String EXCHANGE_NAME = "member.exchange";
    // Queue 名稱
    public static final String QUEUE_NAME = "member.created.queue";
    // Routing Key
    public static final String ROUTING_KEY = "member.created";

    // 建立 Exchange（Topic 類型）
    @Bean
    TopicExchange memberExchange() {
        return new TopicExchange(EXCHANGE_NAME);
    }

    // 建立 Queue（持久化）
    @Bean
    Queue memberCreatedQueue() {
        return QueueBuilder.durable(QUEUE_NAME).build();
    }

    // 綁定 Queue 到 Exchange
    @Bean
    Binding binding(Queue memberCreatedQueue, TopicExchange memberExchange) {
        return BindingBuilder
                .bind(memberCreatedQueue)
                .to(memberExchange)
                .with(ROUTING_KEY);
    }

    // 使用 JSON 格式傳遞訊息
    @Bean
    MessageConverter jsonMessageConverter() {
        return new Jackson2JsonMessageConverter();
    }
}
