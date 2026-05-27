package com.anthonyfu.provider.controller;

import com.anthonyfu.entity.Member;
import com.anthonyfu.provider.service.MemberService;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/member")
public class MemberController {

    @Autowired
    private MemberService memberService;

    // 根據 ID 查詢
    @GetMapping("/{id}")
    public Member findById(@PathVariable("id") Long id) {
        return memberService.findById(id);
    }

    // 查詢全部
    @GetMapping("/list")
    public List<Member> findAll() {
        return memberService.findAll();
    }

    // 根據名字查詢
    @GetMapping("/name/{name}")
    public List<Member> findByName(@PathVariable("name") String name) {
        return memberService.findByName(name);
    }

    // 新增會員
    @PostMapping("/add")
    public Member add(@RequestBody Member member) {
        return memberService.addMember(member);
    }
}
