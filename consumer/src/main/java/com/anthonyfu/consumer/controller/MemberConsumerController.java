package com.anthonyfu.consumer.controller;

import com.anthonyfu.consumer.feign.MemberFeignClient;
import com.anthonyfu.entity.Member;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/consumer/member")
public class MemberConsumerController {
	
    @Autowired
    private MemberFeignClient memberFeignClient;

    // 查詢單筆
    @GetMapping("/{id}")
    public Member findById(@PathVariable("id") Long id) {
        return memberFeignClient.findById(id);
    }

    // 查詢全部
    @GetMapping("/list")
    public List<Member> findAll() {
        return memberFeignClient.findAll();
    }

    // 新增
    @PostMapping("/add")
    public Member add(@RequestBody Member member) {
        return memberFeignClient.add(member);
    }
}
