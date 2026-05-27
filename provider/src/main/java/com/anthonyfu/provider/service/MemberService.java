package com.anthonyfu.provider.service;

import com.anthonyfu.entity.Member;
import com.anthonyfu.provider.repository.MemberRepository;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
public class MemberService {

    @Autowired
    private MemberRepository memberRepository;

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
}
