package com.anthonyfu.consumer.listener;

import com.anthonyfu.entity.event.MemberCreatedEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

@Component
public class MemberEventListener {

    private static final Logger log = LoggerFactory.getLogger(MemberEventListener.class);

    @RabbitListener(queues = "member.created.queue")
    public void handleMemberCreated(MemberCreatedEvent event) {
        log.info("📩 收到會員建立事件：{}", event);

        // 在這裡處理後續邏輯，例如：
        // 1. 發送歡迎郵件
        log.info("📧 發送歡迎郵件給：{}", event.getEmail());

        // 2. 記錄操作日誌
        log.info("📝 記錄操作日誌：會員 {} 已建立", event.getMemberName());

        // 3. 推播通知
        log.info("🔔 推播通知：新會員 {} 加入系統", event.getMemberName());

        log.info("✅ 事件處理完成");
    }
}
