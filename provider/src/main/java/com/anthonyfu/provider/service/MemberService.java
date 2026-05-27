package com.anthonyfu.provider.service;

import java.util.List;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import com.anthonyfu.entity.Member;
import com.anthonyfu.entity.event.MemberCreatedEvent;
import com.anthonyfu.provider.repository.MemberRepository;

@Service
public class MemberService {

    @Autowired
    private MemberRepository memberRepository;

    @Autowired
    private MemberEventPublisher eventPublisher;    // 注入事件發布器
    
    public Member findById(Long memberId) {
        return memberRepository.findById(memberId).orElse(null);
    }
    
    public List<Member> findAll() {
        return memberRepository.findAll();
    }

    public Member addMember(Member member) {
        return memberRepository.save(member);  // JPA 的 save() 會回傳儲存後的物件（含自動產生的 ID）
    }

    public List<Member> findByName(String memberName) {
        return memberRepository.findByMemberName(memberName);
    }

    public Member add(Member member) {
        Member saved = memberRepository.save(member);

        // ✨ 新增成功後，發送事件到 RabbitMQ
        MemberCreatedEvent event = new MemberCreatedEvent(
                saved.getMemberId(),
                saved.getMemberName(),
                saved.getEmail(),
                saved.getDbSource()
        );
        eventPublisher.publishMemberCreated(event);

        return saved;
    }
    
}
