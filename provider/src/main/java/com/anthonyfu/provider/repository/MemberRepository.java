package com.anthonyfu.provider.repository;

import com.anthonyfu.entity.Member;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface MemberRepository extends JpaRepository<Member, Long> {

    // JPA 自動根據方法名產生 SQL，不需要寫實作！
    // findAll()        → SELECT * FROM member              （繼承自 JpaRepository）
    // findById(Long)   → SELECT * FROM member WHERE id=?   （繼承自 JpaRepository）
    // save(Member)     → INSERT / UPDATE                   （繼承自 JpaRepository）

    // 自訂查詢：根據名字查（JPA 會自動產生 SQL）
    List<Member> findByMemberName(String memberName);
}
