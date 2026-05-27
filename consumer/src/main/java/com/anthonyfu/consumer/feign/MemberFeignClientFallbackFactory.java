package com.anthonyfu.consumer.feign;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.cloud.openfeign.FallbackFactory;
import org.springframework.stereotype.Component;

@Component
public class MemberFeignClientFallbackFactory implements FallbackFactory<MemberFeignClient> {

    private static final Logger log = LoggerFactory.getLogger(MemberFeignClientFallbackFactory.class);

    @Override
    public MemberFeignClient create(Throwable cause) {
        // 記錄錯誤原因
        log.error("MemberFeignClient 呼叫失敗，觸發降級！原因：{}", cause.getMessage());

        // 返回 fallback 實例
        return new MemberFeignClientFallback();
    }
}
