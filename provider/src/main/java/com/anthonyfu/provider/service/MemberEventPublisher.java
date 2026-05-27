package com.anthonyfu.provider.service;

import com.anthonyfu.entity.event.MemberCreatedEvent;
import com.anthonyfu.provider.config.RabbitMQConfig;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class MemberEventPublisher {

    private static final Logger log = LoggerFactory.getLogger(MemberEventPublisher.class);

    @Autowired
    private RabbitTemplate rabbitTemplate;

    public void publishMemberCreated(MemberCreatedEvent event) {
        log.info("📤 發送會員建立事件：{}", event);
        rabbitTemplate.convertAndSend(
                RabbitMQConfig.EXCHANGE_NAME,
                RabbitMQConfig.ROUTING_KEY,
                event
        );
        log.info("✅ 事件已發送到 RabbitMQ");
    }
}
