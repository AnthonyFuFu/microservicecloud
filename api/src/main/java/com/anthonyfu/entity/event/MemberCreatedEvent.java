package com.anthonyfu.entity.event;

import java.io.Serializable;
import java.time.LocalDateTime;

public class MemberCreatedEvent implements Serializable {

    private static final long serialVersionUID = 1L;

    private Long memberId;
    private String memberName;
    private String email;
    private String dbSource;
    private LocalDateTime createdAt;

    // 無參建構子（序列化需要）
    public MemberCreatedEvent() {}

    public MemberCreatedEvent(Long memberId, String memberName, String email, String dbSource) {
        this.memberId = memberId;
        this.memberName = memberName;
        this.email = email;
        this.dbSource = dbSource;
        this.createdAt = LocalDateTime.now();
    }

    // Getters & Setters
    public Long getMemberId() { return memberId; }
    public void setMemberId(Long memberId) { this.memberId = memberId; }

    public String getMemberName() { return memberName; }
    public void setMemberName(String memberName) { this.memberName = memberName; }

    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }

    public String getDbSource() { return dbSource; }
    public void setDbSource(String dbSource) { this.dbSource = dbSource; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    @Override
    public String toString() {
        return "MemberCreatedEvent{" +
                "memberId=" + memberId +
                ", memberName='" + memberName + '\'' +
                ", email='" + email + '\'' +
                ", createdAt=" + createdAt +
                '}';
    }
}
