package com.anthonyfu.consumer.feign;

import com.anthonyfu.entity.Member;
import org.springframework.stereotype.Component;

import java.util.Collections;
import java.util.List;

@Component
public class MemberFeignClientFallback implements MemberFeignClient {

    @Override
    public Member findById(Long id) {
        // Provider 掛了時返回的降級資料
        Member fallbackMember = new Member();
        fallbackMember.setMemberId(0L);
        fallbackMember.setMemberName("服務暫時不可用（fallback）");
        fallbackMember.setEmail("N/A");
        fallbackMember.setDbSource("N/A");
        return fallbackMember;
    }

    @Override
    public List<Member> findAll() {
        Member fallbackMember = new Member();
        fallbackMember.setMemberId(0L);
        fallbackMember.setMemberName("服務暫時不可用（fallback）");
        fallbackMember.setEmail("N/A");
        fallbackMember.setDbSource("N/A");
        return Collections.singletonList(fallbackMember);
    }

    @Override
    public Member add(Member member) {
        Member fallbackMember = new Member();
        fallbackMember.setMemberId(0L);
        fallbackMember.setMemberName("新增失敗，服務暫時不可用（fallback）");
        fallbackMember.setEmail("N/A");
        fallbackMember.setDbSource("N/A");
        return fallbackMember;
    }
}
