package com.anthonyfu.consumer.feign;

import com.anthonyfu.entity.Member;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@FeignClient(
    value = "MICROSERVICECLOUD-MEMBER",
    // fallback = MemberFeignClientFallback.class, 二擇一
    fallbackFactory = MemberFeignClientFallbackFactory.class   // 改用 fallbackFactory （推薦）
)
public interface MemberFeignClient {

    @GetMapping("/member/{id}")
    Member findById(@PathVariable("id") Long id);

    @GetMapping("/member/list")
    List<Member> findAll();

    @PostMapping("/member/add")
    Member add(@RequestBody Member member);
}
